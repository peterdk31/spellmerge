extends "res://tests/support/suite.gd"
## The card rules check (rules R3, docs/milestones/M2-rules.md, rule 1 "works or wasted"): every
## card in content/spells/ on every carrier either changes what happens in the game or is listed
## by the compiler as wasted. Nothing does nothing silently.
##
## It keeps no list of cards or carriers (owner, 2026-10-29: "It should just auto discover new
## cards and carriers"). It asks the registry for every card: the carrier cards are the carriers, and every
## modifier, trigger, infusion and multicast card is tried on each of them. A new card or carrier
## is checked the day it lands.
##
## A cell: compile the card on the carrier (`[card, carrier]`; a trigger gets a plain payload
## after its carrier). When
## the compiler lists the card as wasted: W. Otherwise the cast runs
## in a small world (tests/support/card_rules_world.gd: the real Spells, projectile manager, Combat,
## Entities and actor kit) and its trace (every hit with its whole profile, damage, statuses, moves,
## area hits, spawns, blocks, the shots' paths and sizes, the beams and swings, the actors' places
## and health) is compared with the same cast without the card. A different trace: ✓. The same: ✗,
## "`card` on `carrier` does nothing and is not listed as wasted", and the test fails.
##
## "Without the card": a trigger, an infusion or a multicast is left out. A modifier with a
## behaviour is swapped for a copy of itself with no behaviour, so its numbers (damage, speed,
## size) cancel out and the cell says whether the *behaviour* does something there (heavy's speed
## on a dash does not count as heavy working on a dash). A modifier of numbers only is left out.
##
## The scene: the wizard's hand at (0, 0), aiming along +x; a teammate behind it. What else stands
## there is chosen by what the card does (its `ModifierBase.Behaviour` or `TriggerBase.Event`, read
## from the enums), never by the card's id or the carrier's: homing gets a target off the line,
## bounce a wall, ghost a wall with a target behind it, shield and deflect an enemy that shoots at
## the wizard, on kill a target that dies, on hurt the wizard hurt or an enemy that shoots (a body of the carrier's own is hurt when it is), orbit the open with what circles written down, on reaction a target with a
## status the carrier's infusion reacts with (see `behaviour_scenes` and `event_scenes`). How far
## along the line things stand is the carrier's reach, chosen by its `CarrierCard.carrier` (`reach`). A
## card whose behaviour or event has no scene yet fails with "no probe for ...", and a carrier
## that has none with "no reach for ...", so a new kind of card or carrier brings its
## probe in the same PR.
##
## The other way round (R4b): a W cell is also played with the card forced on, and fails with
## "`card` on `carrier` is listed as wasted but changes the cast" when that trace differs
## (slam was once wrongly listed, found by hand). The seam is one test-only switch,
## `StaffCompiler.keep_wasted`: with it the compiler keeps every card its waste table would drop
## (a behaviour, numbers, an infusion, a trigger that "never fires" and its payload), and the
## runtime, which does not read the table, alone decides what the card does. Both casts are
## compiled with it on. A wasted card's costs are no effect: a modifier of numbers only is compared
## with a copy of it that keeps only its costs (`_costs_of`: mana, a slower cast, less damage), a
## behaviour modifier with its plain copy as above.
##
## The Pulse card (docs/CARRIERS.md, "Pulse: a ring from the cast point"; props W9a) is a column of
## its own, as every carrier card, and played in a payload in two more, `on it` and `on its body`,
## each the way a staff reaches it: a modifier or an infusion followed by the Pulse card. On it: the
## Pulse in the payload of `on hit` on a piercing shot that hits the target (`_bearer_prefix`): it
## pierces, so the shot that fired the payload flies on and the Pulse is round it (cast at once in
## the enemy shooter's scene: its shots end on the target, so none comes near the wizard). On its
## body: the payload of `on cast` on a shot (`_body_prefix`), which the wizard's body casts, so the
## Pulse is round that body (as a totem's or a dashing wizard's payload's is; owner, 2026-11-06).
## Only modifiers and infusions are played on the two payload columns, so the triggers' and
## multicasts' cells there are `–`. A Pulse round a bare point (a payload whose shot is gone) has no
## column: a shield or a recoil there has no one to guard or push, which the waste table does not
## know (as for every carrier a point casts), still open with the owner (2026-11-12).
##
## **A relic's grafts** (run loop RL7a, `CardGraft`): every graft of every relic of the registry is
## played on every carrier card as its card is, the relic handed to the wizard's Caster
## (`Caster.set_relics`) and the cast the carrier alone (a payload's graft: the carrier fired at once by
## `on cast` on a plain shot, `_body_prefix`). A graft is kept exactly where it fits its carrier and its
## card is not wasted there (W where its card is, – where it does not fit); kept, the trace must differ
## from the cast without the relic (✓), and wasted, forced on, it must not
## (`test_every_graft_works_or_is_wasted_on_every_carrier`).
##
## It prints the matrix of every kind (✓ works, W wasted, ✗ silent no-op) so a PR shows coverage.
## Rule 2 (a card's effect survives a bounce, a jump, an echo, a payload) is checked by hand-written
## probes on the bolt: tests/core/test_card_rule_legs.gd.
##
## The runner plays it in six processes side by side (tests/support/suite.gd, "shards"):
# unit-test-shards: 6

const TestLevel := preload("res://tests/support/card_level.gd")
const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const WORKS: String = "✓"
const WASTED: String = "W"
const SILENT: String = "✗"
const NO_PROBE: String = "?"
## A card that is not played on a payload's Pulse column (a trigger, a multicast).
const NOT_THERE: String = "–"

## The longest a cast runs (a rune lives 8 s).
const LONGEST: float = 9.5
## Seconds a cast runs past its carrier's life.
const AFTER_LIFE: float = 1.5
## Where the teammate stands (behind the wizard, off every line).
const ALLY_AT: Vector2 = Vector2(-40.0, 40.0)
## How far behind the wizard the target behind it stands.
const BACK_AT: float = 30.0
## How far off the line the side target stands, and the second target off the first.
const SIDE: float = 30.0
## The steps a carrier that goes under the ground is steered between, long enough to tell its speed by.
const UNDER_WALK := Vector2i(20, 24)
## How long the wizard of a `step_back` scene walks back, from the step after its carrier's
## wind-up: at a wizard's walk (90 a second) well past `on near`'s arming distance
## (SpellLimits.NEAR_ARM_DISTANCE) from a carrier its reach ahead.
const STEP_BACK_SECONDS: float = 1.0
const SECOND: float = 45.0
## How far from the target on the line the rest of a crowd stands.
const CROWD: float = 16.0
## Where the teammate stands that sends a shot through a carrier that opens a way through (a
## portal), the point on the aim line it aims at (a portal's mouth, a step ahead) and the step it
## casts at. It stands ahead and to the side, so its shot comes down into the mouth clear of the
## wizard's body, and out of the exit clear of the target off the line, unless the portal's cards
## turn it.
const COURIER_AT: Vector2 = Vector2(60.0, -60.0)
const COURIER_AIM: float = 24.0
const COURIER_STEP: int = 0
## Where the teammate stands that sends a shot through a carrier that gives its cards to what comes
## into it (a field): behind the wizard and a little to the side, its shot to the target on the line
## coming into the field (where its reach puts it, or short of a wall) a step before any wall (a shot
## that comes in and meets a wall in one step ends there before the field catches it).
const FIELD_COURIER_AT: Vector2 = Vector2(-40.0, -16.0)
## A carrier that acts when it is struck (a bell, `STRUCK_CARRIERS`) is struck by a teammate's shots from
## above it, where no scene's target stands in their way: when they leave (steps after the cast's: once it stands, and again) and how far off.
const STRUCK_CARRIERS: Array[StringName] = [&"bell"]
const STRIKER_FAR: float = 90.0
const STRIKER_STEP: int = 50
const STRIKER_AGAIN: Array[int] = [100]
## How far behind the target on the line the enemy shooter stands.
const SHOOTER_BEHIND: float = 70.0
## The wizard casts when an enemy shot is this much further than its carrier's reach.
const SHOT_NEAR: float = 10.0
## The steps after which the wizard is hurt in the on-hurt scene.
const HURT_STEPS: Array[int] = [2, 20, 60]
## Staff spread in degrees, so a card that changes aim (sniper) has something to change.
const SPREAD: float = 4.0
## Print the first differing line of every ✓ cell (for checking a probe by hand).
const EXPLAIN: bool = false
## Only this carrier (for checking a probe by hand); empty for all.
const ONLY_CARRIER: String = ""
## How many tests the modifiers' matrix is split into (see `_modifier_part`).
const MODIFIER_PARTS: int = 6

var _registry: Node
var _shelf: World.Shelf
var _compiler: SpellsScript
var _staff: StaffBase
var _carrier_cards: Array[CarrierCard] = []
var _modifiers: Array[ModifierBase] = []
var _triggers: Array[TriggerBase] = []
var _elements: Array[ElementBase] = []
var _multicasts: Array[MulticastBase] = []
## The plain payload a trigger fires: the straight carrier with the most
## shots, so a fire shows wherever it happens.
var _payload: CarrierCard = null
## What the enemy shooter casts: the straight carrier of one shot that reaches
## furthest.
var _shot: CarrierCard = null
## What the `on it` column's payload is fired from in the enemy shooter's scene: the straight
## carrier of one shot that lives longest, so it flies on through the shooter's stream long enough
## to meet its shots (`_shot`, small and fast, passes them between two steps).
var _lasting: CarrierCard = null
## The Pulse card (the carrier card whose carrier is `pulse`), played after a card on a Pulse column.
var _pulse: CarrierCard = null
## The matrix's columns: every carrier card, then a stand-in carrier card for each way a Pulse is
## played in a payload (`ON_IT_COLUMN`, `BODY_COLUMN`; not a card, never in a staff: the Pulse card
## is played there).
var _columns: Array[CarrierCard] = []
## What comes before the cards of the `on it` column (`on hit`, a pierce card, `_shot`; `_lasting`
## in the shooter's scene: `_bearer_shooter_prefix`).
var _bearer_prefix: Array[StringName] = []
var _bearer_shooter_prefix: Array[StringName] = []
## What comes before the cards of the `on its body` column: `on cast`, `_shot`.
var _body_prefix: Array[StringName] = []
## The ids of the payload columns' stand-in carrier cards.
const BODY_COLUMN: StringName = &"on its body"
const ON_IT_COLUMN: StringName = &"on it"
## True while a multicast is given one carrier only, not the ones it asks for: one that adds no
## carrier at all must change the cast or be wasted (owner, 2026-11-06).
var _one_carrier: bool = false
## Trace by scene key, for the casts without the card.
var _baselines: Dictionary = {}
## The relics the wizard's Caster is handed in `_run` (a graft's cells), none for every other cell.
var _relics: Array[RelicBase] = []
## Every relic of the registry with grafts.
var _grafting: Array[RelicBase] = []


func before_each() -> void:
	# At the level CARD_LEVEL asks for (run loop RL6a; tests/support/card_level.gd): 1 unless set.
	TestLevel.begin()
	_registry = own(RegistryScript.new()) as Node
	_registry.call("scan")
	_shelf = own(World.Shelf.new()) as World.Shelf
	_shelf.base = _registry
	_compiler = own(SpellsScript.new()) as SpellsScript
	_compiler.registry = _shelf
	_staff = StaffBase.new()
	_staff.id = &"card_rules"
	_staff.slots = 16
	_staff.cooldown = 0.0
	_staff.spread = SPREAD
	_baselines.clear()
	_discover()


func after_each() -> void:
	TestLevel.end()


func _discover() -> void:
	_carrier_cards.clear()
	_modifiers.clear()
	_triggers.clear()
	_elements.clear()
	_multicasts.clear()
	for card: Resource in _registry.call("get_all", &"spells"):
		if card is CarrierCard:
			# (As the wizard who casts it holds it: the Katana's storm, its `wizard_move`.)
			_carrier_cards.append((card as CarrierCard).in_hands(false))
		elif card is ModifierBase:
			_modifiers.append(card as ModifierBase)
		elif card is TriggerBase:
			_triggers.append(card as TriggerBase)
		elif card is ElementBase:
			_elements.append(card as ElementBase)
		elif card is MulticastBase:
			_multicasts.append(card as MulticastBase)
	_grafting.clear()
	for relic: Resource in _registry.call("get_all", &"relics"):
		if relic is RelicBase and not (relic as RelicBase).grafts.is_empty():
			_grafting.append(relic as RelicBase)
	_payload = null
	_shot = null
	_lasting = null
	_pulse = null
	for carrier_card in _carrier_cards:
		if carrier_card.carrier == &"pulse":
			_pulse = carrier_card
		if carrier_card.carrier != &"atom":
			continue
		if _payload == null or carrier_card.shots > _payload.shots:
			_payload = carrier_card
		if carrier_card.shots == 1 and (_shot == null or carrier_card.speed * carrier_card.lifetime > _shot.speed * _shot.lifetime):
			_shot = carrier_card
		if carrier_card.shots == 1 and (_lasting == null or carrier_card.lifetime > _lasting.lifetime):
			_lasting = carrier_card
	_columns.assign(_carrier_cards)
	_bearer_prefix.clear()
	_body_prefix.clear()
	_bearer_shooter_prefix.clear()
	if _shot == null or _pulse == null:
		return
	for trigger in _triggers:
		if trigger.event == TriggerBase.Event.HIT:
			_bearer_prefix.append(trigger.id)
		elif trigger.event == TriggerBase.Event.CAST:
			_body_prefix.append(trigger.id)
	_body_prefix.append(_shot.id)
	for modifier in _modifiers:
		if modifier.behaviour == ModifierBase.Behaviour.NONE and modifier.extra_pierce > 0:
			_bearer_prefix.append(modifier.id)
			break
	_bearer_shooter_prefix.assign(_bearer_prefix)
	_bearer_prefix.append(_shot.id)
	_bearer_shooter_prefix.append(_lasting.id)
	var on_it := CarrierCard.new()
	on_it.id = ON_IT_COLUMN
	on_it.carrier = _pulse.carrier
	on_it.speed = _shot.speed
	on_it.lifetime = _shot.lifetime
	_columns.append(on_it)
	var on_body := CarrierCard.new()
	on_body.id = BODY_COLUMN
	on_body.carrier = _pulse.carrier
	on_body.speed = _pulse.speed
	on_body.lifetime = _pulse.lifetime
	on_body.radius = _pulse.radius
	_columns.append(on_body)


# --- The probes --------------------------------------------------------------------------------

## The scenes, each a Dictionary of what stands there besides the wizard and its teammate (and
## `name`). Keys: `line` (a target on the aim line at the carrier's reach), `crowd` (three more
## round it, one just behind), `second` (one more near it, off the line), `side` (a target off the line only),
## `wall` (a wall across the line at that fraction of the reach), `behind` (a target just past that
## wall), `back` (a target behind the wizard, on the line), `shooter` (an enemy past the reach shooting along the line at the wizard all the time; the
## wizard casts once one of its shots is near),
## `donor` (the target on the line cast an infused shot just before), `weak` (that target dies of
## any one hit: WEAK_HEALTH), `status` (that target has a status the carrier's infusion reacts with), `hurt` (the
## wizard is hurt now and then), `repeat` (the wizard keeps casting whenever its staff is ready),
## `with` (a modifier of that behaviour joins both casts), `with_cards` (these cards do), `friend_post` (a
## teammate lays a rune with Fence past where the carrier hangs, a target between), `step_back` (the wizard walks back once
## its carrier is out). `open` is nothing at all.
const LINE: Dictionary = {"name": "target", "line": true}
const OPEN: Dictionary = {"name": "open"}
const CROWD_AGAIN: Dictionary = {"name": "a crowd, cast again", "line": true, "crowd": true, "repeat": true}
## The same from a staff with a cooldown of its own (`cooldown`, seconds; most staffs have one): a
## shorter wind-down shows there on a carrier that keeps its caster in the air about as long as its
## wind-down (a Leap: it casts nothing until it lands, the owner 2026-12-01, so on a staff with no
## cooldown the next cast waits for the landing either way).
const COOLED_AGAIN: Dictionary = {"name": "a crowd, cast again, the staff's own cooldown", "line": true, "crowd": true, "repeat": true, "cooldown": 0.15}
## Nothing in the way, the staff pressed again now and then (`again`: at these steps; `on
## recast`), busy or not. Without the card the carrier holds its payload under a trigger that stays
## quiet here (`stand_in`: `on hurt`, and no one is hurt), so both staffs cast the same cycle and
## only the recast differs.
## Another staff of the wizard casts (an atom aimed behind) while the carrier lives: `on any cast`.
const OPEN_OTHER: Dictionary = {"name": "open, another staff casts", "other": [6, 9, 14, 22, 40, 70]}
const OPEN_AGAIN: Dictionary = {"name": "open, pressed again", "again": [6, 9, 14, 22, 40, 70], "stand_in": TriggerBase.Event.HURT}
const SIDE_TARGET: Dictionary = {"name": "target off the line", "side": true}
## The same, and once its carrier is out the wizard walks back STEP_BACK_SECONDS (`step_back`): an
## `on near` on a carrier it leaves in the world (a rune, a portal) is armed only once its caster has
## stepped away from it (the owner, 2026-12-14; `SpellLasting._lc_near`).
const SIDE_STEP_BACK: Dictionary = {"name": "target off the line, the wizard steps back", "side": true, "step_back": true}
## The same, cast again while it lasts: a zap is a chance (50% a body a shot), so one shot may
## pass the target without zapping it; a stream of them does not.
const SIDE_AGAIN: Dictionary = {"name": "target off the line, cast again", "side": true, "repeat": true}
const TWO_TARGETS: Dictionary = {"name": "two targets", "line": true, "second": true}
const SHOOTER: Dictionary = {"name": "enemy shooter", "shooter": true}
const WALL: Dictionary = {"name": "wall, target behind", "wall": 0.6, "back": true}
const BACK: Dictionary = {"name": "target behind", "back": true}
const WALL_TARGET: Dictionary = {"name": "target behind a wall", "wall": 0.4, "behind": true}
## A wall just past the target on the line and one more behind it, off the line (`behind_y`): what
## goes on from the target (a payload's ring where its shot hit it, which the target itself shadows
## straight behind) meets the wall.
const WALL_PAST: Dictionary = {"name": "wall past the target, one behind it off the line", "wall": 1.05, "behind": true, "behind_y": 30.0, "line": true}
## The crowd with a ring of shots cast at once (Nova joins both casts): what is between them shows.
const RING_CROWD: Dictionary = {"name": "a crowd, a ring of shots, cast again", "line": true, "crowd": true, "side": true, "repeat": true, "with": ModifierBase.Behaviour.NOVA}
## A shot that hangs where its flight ends (Linger, in `with_cards`), a teammate's fenced rune past it,
## and a target between the two (`friend_post`).
const FRIENDS_POST: Dictionary = {"name": "a teammate's post past a target", "with_cards": [&"linger"], "friend_post": true}
const SHIELDED: Dictionary = {"name": "enemy shooter, shield", "shooter": true, "with": ModifierBase.Behaviour.SHIELD}
const WEAK: Dictionary = {"name": "target dies", "line": true, "weak": true}
## Off the line: a payload's Pulse kills it, not the shot that carries the payload.
const WEAK_ASIDE: Dictionary = {"name": "target off the line dies", "side": true, "weak": true}
## A tenth of its health is left of the target, more than any one hit takes, on the line or off it.
const WORN: Dictionary = {"name": "target with little left", "line": true, "worn": true}
const WORN_ASIDE: Dictionary = {"name": "target off the line with little left", "side": true, "worn": true}
## The weak target's health: any hit takes it, an atom's speck too.
const WEAK_HEALTH: float = 0.01
const HURT: Dictionary = {"name": "wizard hurt", "hurt": true}
const REACTING: Dictionary = {"name": "target with a status", "line": true, "status": true}
const REACTING_TWO: Dictionary = {"name": "target with a status, one more past its reaction's reach", "line": true, "status": true, "apart": true}
## Nothing in the way; every sample the trace also says which of the wizard's shots circle (their
## motion is the manager's orbit) and which way each beam points, so a carrier that circles or
## sweeps shows it (`circling`; Orbit, docs/milestones/carrier-modifiers.md Part 5).
const CIRCLING: Dictionary = {"name": "open, what circles", "circling": true}


## Nothing in the way, a card that adds shots in both casts (`more_shots`): what a card does with more
## than one shot (Broadside).
const MORE_SHOTS: Dictionary = {"name": "open, more shots", "more_shots": true}


## The scenes in which a modifier of `behaviour` shows what it does (it works when one of them
## shows a change), or [] when there is no probe for it yet.
static func behaviour_scenes(behaviour: int) -> Array[Dictionary]:
	match behaviour:
		ModifierBase.Behaviour.NONE:
			# Numbers: damage, pierce, size, speed and cooldown show on targets, a crowd and casts
			# made again; a longer or slower life in the open.
			return [CROWD_AGAIN, OPEN, COOLED_AGAIN]
		ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.MAGNET, ModifierBase.Behaviour.SECOND_LOOK:
			return [SIDE_TARGET]
		ModifierBase.Behaviour.ZAP:
			return [SIDE_TARGET, SIDE_AGAIN]
		ModifierBase.Behaviour.FENCE:
			# One shot is a post, joined to the next casts' or to those cast with it.
			return [CROWD_AGAIN, RING_CROWD, FRIENDS_POST]
		ModifierBase.Behaviour.CHAIN:
			return [TWO_TARGETS]
		ModifierBase.Behaviour.SHIELD, ModifierBase.Behaviour.DEFLECT:
			return [SHOOTER]
		ModifierBase.Behaviour.BLAST, ModifierBase.Behaviour.ECHO, ModifierBase.Behaviour.HEAVY, ModifierBase.Behaviour.SIPHON, ModifierBase.Behaviour.STICKY, ModifierBase.Behaviour.POSSESS, ModifierBase.Behaviour.PULL, ModifierBase.Behaviour.REEL, ModifierBase.Behaviour.PENTA, ModifierBase.Behaviour.SKYFALL, ModifierBase.Behaviour.BARRIER, ModifierBase.Behaviour.PLOW, ModifierBase.Behaviour.SPILL:
			return [LINE]
		ModifierBase.Behaviour.SNIP:
			return [WORN, WORN_ASIDE]
		ModifierBase.Behaviour.SECOND_CHANCE:
			return [WEAK, WEAK_ASIDE]
		ModifierBase.Behaviour.OUTBREAK:
			return [REACTING_TWO]
		ModifierBase.Behaviour.HOLD:
			# A held carrier lives on, and a held Pulse strikes again: what stands on the line is struck.
			return [OPEN, LINE]
		ModifierBase.Behaviour.RECOIL, ModifierBase.Behaviour.LINGER, ModifierBase.Behaviour.SPIRAL, ModifierBase.Behaviour.GROWTH, ModifierBase.Behaviour.CURL:
			return [OPEN]
		ModifierBase.Behaviour.RETURN:
			# A shot comes back the way it went; a ring that shrinks home strikes what it passes again.
			return [OPEN, LINE]
		ModifierBase.Behaviour.MIRROR, ModifierBase.Behaviour.NOVA:
			# A nova is a mirror with eight ways: one of them goes behind.
			return [BACK]
		ModifierBase.Behaviour.BOUNCE:
			return [WALL]
		ModifierBase.Behaviour.GHOST:
			return [WALL_TARGET, WALL_PAST]
		ModifierBase.Behaviour.ORBIT:
			return [CIRCLING]
		ModifierBase.Behaviour.BROADSIDE:
			return [MORE_SHOTS]
		ModifierBase.Behaviour.TOTEM:
			# The totem is planted ahead and casts at what stands on the line.
			return [LINE]
		ModifierBase.Behaviour.TAUNT:
			# What stays behind leaves a lure, or its body taunts (the entities' line counts them).
			return [OPEN]
	return []


## The scenes in which a trigger of `event` fires.
static func event_scenes(event: int) -> Array[Dictionary]:
	match event:
		TriggerBase.Event.HIT:
			return [LINE]
		TriggerBase.Event.EXPIRE, TriggerBase.Event.TIMER, TriggerBase.Event.CAST:
			return [OPEN]
		TriggerBase.Event.BLOCK:
			return [SHIELDED]
		TriggerBase.Event.KILL:
			return [WEAK]
		TriggerBase.Event.WALL:
			return [WALL]
		TriggerBase.Event.HURT:
			# The wizard hurt, or a carrier that is a body of its own shot at.
			return [HURT, SHOOTER]
		TriggerBase.Event.REACTION:
			return [REACTING]
		TriggerBase.Event.RECAST:
			return [OPEN_AGAIN]
		TriggerBase.Event.NEAR:
			# A foe beside the carrier's way, or on it: the payload goes off as it comes near.
			# A carrier left in the world arms only once its caster steps away from it.
			return [SIDE_TARGET, LINE, SIDE_STEP_BACK]
		TriggerBase.Event.ANY_CAST:
			# Another staff casts while the carrier lives (its own is often still busy then).
			return [OPEN_OTHER]
	return []


## How far along the aim a carrier of `carrier_card` acts (where its target stands), by its carrier; -1
## when there is no rule for its carrier yet.
static func reach(carrier_card: CarrierCard) -> float:
	if carrier_card.id == BODY_COLUMN:
		# On its body: inside its ring round the wizard, as on you.
		return carrier_card.speed * carrier_card.lifetime * 0.75
	if carrier_card.id == ON_IT_COLUMN:
		# On it: where the shot that fires it hits (its stand-in has that shot's numbers).
		return minf(carrier_card.speed * carrier_card.lifetime * 0.5, 90.0)
	match carrier_card.carrier:
		&"atom", &"swap", &"polymorph":
			return minf(carrier_card.speed * carrier_card.lifetime * 0.5, 90.0)
		&"rocket":
			# On its way, near enough that it gets there slow, well inside its life (it flies most of
			# its way late).
			return minf(carrier_card.speed * carrier_card.lifetime * 0.2, 60.0)
		&"pulse":
			# On you: inside the ring it grows round the wizard (as far as `speed` x `lifetime`).
			return carrier_card.speed * carrier_card.lifetime * 0.75
		&"beam":
			return minf(carrier_card.ray_length * 0.5, 90.0)
		&"spray":
			# In its cone, half way out.
			return carrier_card.ray_length * 0.5
		&"swing":
			return carrier_card.ray_length * 0.75
		&"flurry":
			# In the thick of its patch.
			return carrier_card.ray_length * 0.45
		&"claws":
			# Inside its first rake's reach, so every rake meets it.
			return carrier_card.ray_length * 0.75
		&"flail":
			# In its ring, just inside its head's path: the head comes round to it whichever side
			# of the wizard it stands.
			return carrier_card.ray_length * 0.85
		&"smash":
			# Where its ball comes down: slammed there, and struck once more as it is hauled home over it.
			return carrier_card.ray_length
		&"chakram":
			# On its way out, past half way: the ring cuts it going out and again coming back.
			return carrier_card.ray_length * 0.6
		&"hammer":
			# The ring's middle: it strikes `ray_length` ahead and grows to `radius`.
			return carrier_card.ray_length
		&"javelin":
			# On its line, past half way: its thrust pierces the target and the crowd's one behind
			# it at once, driving that one on past its reach, where a longer reach finds it again.
			return carrier_card.ray_length * 0.6
		&"whip":
			# Far out on its lash, where it cracks: the first body on its line is the target, pulled in.
			return carrier_card.ray_length * 0.75
		&"rune":
			return carrier_card.radius
		&"pool":
			# In the puddle: it spreads `ray_length` ahead.
			return carrier_card.ray_length
		&"wall":
			return SpellLimits.WALL_REACH
		&"dash":
			# On its way: a dash strikes what its body passes (rules R4c).
			return carrier_card.ray_length * 0.5
		&"teleport":
			# Where it lands: a teleport strikes what is there (rules R4c).
			return carrier_card.ray_length
		&"leap":
			# Where it lands: a leap strikes round there, as wide as its `radius`.
			return carrier_card.ray_length + carrier_card.radius * 0.5
		&"burrow":
			# Beside it: a caster nobody steers comes up where it went under, striking as wide as its `radius`.
			return carrier_card.radius * 0.6
		&"lob":
			# Where it lands: it bursts round there, as wide as its `radius`.
			return carrier_card.ray_length
		&"bell":
			# Shut in it with its caster, on whom it falls.
			return carrier_card.radius * 0.5
		&"thunderbolt":
			# In its circle: it strikes its caster's own spot, as wide as its `radius`.
			return carrier_card.radius * 0.5
		&"saw":
			# On its way: it rolls along the aim and grinds what it passes, well inside its life.
			return minf(carrier_card.speed * carrier_card.lifetime * 0.3, 90.0)
		&"wisps":
			# Where its swarm mills: half its `ray_length` ahead (its wisps sting what comes in).
			return carrier_card.ray_length * 0.5
		&"portal":
			# Its exit: what stands there goes through to the mouth.
			return carrier_card.ray_length
		&"black_hole":
			# In its way: it opens at the staff's tip and drifts on at its `speed`, crushing what its
			# core touches.
			return carrier_card.speed
		&"field":
			# Past it: what stands there is where the shots through it go on to, and a wall at a share
			# of it stands past where the field's middle is, or the field lies short of it.
			return carrier_card.ray_length + carrier_card.radius * 2.0
	return -1.0


# --- The tests ---------------------------------------------------------------------------------

func test_it_finds_the_cards_and_carriers_itself() -> void:
	check(_carrier_cards.size() >= 2, "the registry has carriers (%d)" % _carrier_cards.size())
	check(not _modifiers.is_empty() and not _triggers.is_empty(), "and modifiers and triggers")
	check(_payload != null, "a straight carrier to fire as a payload")
	check(_shot != null, "a straight carrier of one shot for the enemy shooter")
	for carrier_card in _carrier_cards:
		check(reach(carrier_card) >= 0.0, "no reach for the carrier %s of `%s`: add it to `reach`" % [carrier_card.carrier, carrier_card.id])


func test_the_same_cast_writes_the_same_trace() -> void:
	# Without this a ✓ could be noise: every carrier, cast alike twice, in the busiest scenes.
	for carrier_card in _carrier_cards:
		var cards: Array[StringName] = [carrier_card.id]
		for scene: Dictionary in [CROWD_AGAIN, SHOOTER]:
			var seconds: float = minf(carrier_card.wind_up + carrier_card.lifetime + AFTER_LIFE, LONGEST)
			var first: PackedStringArray = _run(cards, carrier_card, scene, seconds)
			var second: PackedStringArray = _run(cards, carrier_card, scene, seconds)
			check(first == second, "`%s` in the scene %s writes another trace the second time: %s" % [carrier_card.id, scene["name"], _first_difference(first, second)])
			check(not first.is_empty(), "`%s` in the scene %s writes something" % [carrier_card.id, scene["name"]])


func test_forcing_keeps_every_wasted_card() -> void:
	# The seam of the W check: with `keep_wasted` nothing on a carrier is listed as wasted.
	var forced: int = 0
	for carrier_card in _carrier_cards:
		for modifier in _modifiers:
			var cards: Array[StringName] = [modifier.id, carrier_card.id]
			if not _compiler.compile_staff(cards, _staff).wasted.has(0):
				continue
			StaffCompiler.keep_wasted = true
			var kept: CompiledStaff = _compiler.compile_staff(cards, _staff)
			StaffCompiler.keep_wasted = false
			check(not kept.wasted.has(0), "`%s` on `%s` is kept when forced" % [modifier.id, carrier_card.id])
			check(kept.casts[0].group.spells[0].modifier_ids.has(modifier.id), "and rides on it")
			forced += 1
		for trigger in _triggers:
			var cards: Array[StringName] = [trigger.id, carrier_card.id, _payload.id]
			if not _compiler.compile_staff(cards, _staff).wasted.has(0):
				continue
			StaffCompiler.keep_wasted = true
			var kept: CompiledStaff = _compiler.compile_staff(cards, _staff)
			StaffCompiler.keep_wasted = false
			check(not kept.wasted.has(0), "`%s` on `%s` is kept when forced" % [trigger.id, carrier_card.id])
			forced += 1
	check(forced > 0, "some card is wasted somewhere (%d)" % forced)


# The modifiers are most of the matrix: they are played in MODIFIER_PARTS tests, so the runner can
# play them side by side (`unit-test-shards` at the top).
func test_every_modifier_works_or_is_wasted_on_every_carrier_1() -> void:
	_modifier_part(0)


func test_every_modifier_works_or_is_wasted_on_every_carrier_2() -> void:
	_modifier_part(1)


func test_every_modifier_works_or_is_wasted_on_every_carrier_3() -> void:
	_modifier_part(2)


func test_every_modifier_works_or_is_wasted_on_every_carrier_4() -> void:
	_modifier_part(3)


func test_every_modifier_works_or_is_wasted_on_every_carrier_5() -> void:
	_modifier_part(4)


func test_every_modifier_works_or_is_wasted_on_every_carrier_6() -> void:
	_modifier_part(5)


func test_every_trigger_works_or_is_wasted_on_every_carrier() -> void:
	var cards: Array[SpellComponent] = []
	cards.assign(_triggers)
	_matrix("Triggers", cards)


func test_every_infusion_works_or_is_wasted_on_every_carrier() -> void:
	var cards: Array[SpellComponent] = []
	cards.assign(_elements)
	_matrix("Infusions", cards)


func test_every_multicast_works_or_is_wasted_on_every_carrier() -> void:
	var cards: Array[SpellComponent] = []
	cards.assign(_multicasts)
	_matrix("Multicasts", cards)


func test_every_multicast_with_one_carrier_works_or_is_wasted_on_every_carrier() -> void:
	# A multicast that finds no carrier for its extra draws (`double · bolt` alone) adds none: it is
	# wasted unless it does something else (a burst repeats).
	var cards: Array[SpellComponent] = []
	cards.assign(_multicasts)
	_one_carrier = true
	_matrix("Multicasts with one carrier", cards)
	_one_carrier = false


func test_every_graft_works_or_is_wasted_on_every_carrier() -> void:
	check(not _grafting.is_empty(), "the registry has relics with grafts")
	if _payload == null or _shot == null:
		return
	var started: int = Time.get_ticks_msec()
	var lines: PackedStringArray = PackedStringArray()
	var header: PackedStringArray = PackedStringArray([""])
	for carrier_card in _carrier_cards:
		header.append(String(carrier_card.id))
	lines.append("| %s |" % " | ".join(header))
	var silent: int = 0
	for relic in _grafting:
		for at in relic.grafts.size():
			var row: PackedStringArray = PackedStringArray(["%s: %s" % [relic.id, relic.grafts[at].card]])
			for carrier_card in _carrier_cards:
				var cell: String = _graft_cell(relic, at, carrier_card)
				if cell == SILENT:
					silent += 1
				row.append(cell)
			lines.append("| %s |" % " | ".join(row))
	print("\nGrafts × carriers (%s works, %s wasted, %s does not fit, %s silent no-op), %d ✗, %d ms:\n%s\n" % [WORKS, WASTED, NOT_THERE, SILENT, silent, Time.get_ticks_msec() - started, "\n".join(lines)])


# --- The grafts --------------------------------------------------------------------------------

## The cell of graft `at` of `relic` on `carrier_card`: – where it does not fit the carrier, W where its
## card is wasted there (and then the relic must change nothing, forced on), ✓ where it changes the cast,
## ✗ (and a failure) where it is kept and changes nothing.
func _graft_cell(relic: RelicBase, at: int, carrier_card: CarrierCard) -> String:
	if reach(carrier_card) < 0.0 or (not ONLY_CARRIER.is_empty() and String(carrier_card.id) != ONLY_CARRIER):
		return NO_PROBE
	var graft: CardGraft = relic.grafts[at]
	var card := _registry.call("get_resource", &"spells", graft.card) as SpellComponent
	var scenes: Array[Dictionary] = _scenes_of(card)
	if card == null or scenes.is_empty():
		check(false, "no probe for the graft of %s (its card `%s`)" % [relic.id, graft.card])
		return NO_PROBE
	# The relic with this graft alone.
	var one := relic.duplicate() as RelicBase
	one.grafts.assign([graft])
	one.card_changes.clear()
	var in_payload: bool = graft.where == CardGraft.Where.PAYLOAD
	var prefix: Array[StringName] = []
	if in_payload:
		prefix.assign(_body_prefix)
	var cards: Array[StringName] = prefix.duplicate()
	cards.append(carrier_card.id)
	var on: Carrier = Carriers.of(carrier_card.carrier)
	if not graft.fits(on.traits(), on.id(), in_payload):
		check(not _grafted(one, cards, prefix.size()), "the graft of %s is on `%s`, which it does not fit" % [relic.id, carrier_card.id])
		return NOT_THERE
	# Where its card is wasted: the card itself in the staff, in the graft's place.
	var alone: Array[StringName] = prefix.duplicate()
	alone.append(card.id)
	alone.append(carrier_card.id)
	if card is TriggerBase:
		alone.append(_payload.id)
	var wasted: bool = _compiler.compile_staff(alone, _staff).wasted.has(prefix.size())
	var kept: bool = _grafted(one, cards, prefix.size())
	check(kept != wasted, "the graft of %s (`%s`) on `%s` is %s, but its card is %s there" % [relic.id, graft.card, carrier_card.id, "kept" if kept else "wasted", "wasted" if wasted else "kept"])
	var names: PackedStringArray = PackedStringArray()
	for scene in scenes:
		names.append(scene["name"])
		if not kept:
			if _graft_changes(one, cards, carrier_card, scene, true):
				check(false, "the graft of %s (`%s`) on `%s` is wasted but changes the cast (scene: %s)" % [relic.id, graft.card, carrier_card.id, scene["name"]])
			continue
		if _graft_changes(one, cards, carrier_card, scene, false):
			return WORKS
	if not kept:
		return WASTED
	check(false, "the graft of %s (`%s`) on `%s` does nothing and is kept (scene: %s)" % [relic.id, graft.card, carrier_card.id, "; ".join(names)])
	return SILENT


## True when `relic`'s graft is on the carrier in slot `slot` of `cards` compiled with it.
func _grafted(relic: RelicBase, cards: Array[StringName], slot: int) -> bool:
	var relics: Array[RelicBase] = [relic]
	for spell: CompiledSpell in _compiler.compile_staff(cards, _staff, 1.0, -1, PackedInt32Array(), relics).nodes:
		if spell.slot == slot and not spell.grafts.is_empty():
			return true
	return false


## True when `cards` cast with `relic` writes another trace in `scene` than without it. `forced` compiles
## both with `StaffCompiler.keep_wasted`.
func _graft_changes(relic: RelicBase, cards: Array[StringName], carrier_card: CarrierCard, scene: Dictionary, forced: bool) -> bool:
	StaffCompiler.keep_wasted = forced
	var seconds: float = minf(carrier_card.wind_up + carrier_card.lifetime + AFTER_LIFE, LONGEST)
	var key: String = "graft|%s|%s|%s|%s|%s" % [carrier_card.id, scene["name"], ",".join(PackedStringArray(cards)), seconds, forced]
	var before: PackedStringArray
	if _baselines.has(key):
		before = _baselines[key]
	else:
		before = _run(cards, carrier_card, scene, seconds)
		_baselines[key] = before
	_relics = [relic]
	var after: PackedStringArray = _run(cards, carrier_card, scene, seconds, before)
	_relics = []
	StaffCompiler.keep_wasted = false
	if after != before and EXPLAIN:
		print("graft %s on %s (%s%s): %s" % [relic.id, carrier_card.id, scene["name"], ", forced" if forced else "", _first_difference(before, after)])
	return after != before


# --- The matrix --------------------------------------------------------------------------------

## The modifiers' part `part` (from 0) of MODIFIER_PARTS: every MODIFIER_PARTS-th modifier by id,
## from the `part`-th, played by `_play_modifiers`.
func _modifier_part(part: int) -> void:
	var sorted: Array[ModifierBase] = _modifiers.duplicate()
	sorted.sort_custom(func(a: ModifierBase, b: ModifierBase) -> bool: return String(a.id) < String(b.id))
	var cards: Array[SpellComponent] = []
	for i in sorted.size():
		if i % MODIFIER_PARTS == part:
			cards.append(sorted[i])
	check(_modifiers.size() >= MODIFIER_PARTS, "every part has modifiers (%d)" % _modifiers.size())
	_play_modifiers("Modifiers (part %d of %d)" % [part + 1, MODIFIER_PARTS], cards)


## Plays one part of the modifiers: the works-or-wasted matrix.
func _play_modifiers(title: String, cards: Array[SpellComponent]) -> void:
	_matrix(title, cards)


func _matrix(title: String, cards: Array[SpellComponent]) -> void:
	if _payload == null or _shot == null:
		return
	var started: int = Time.get_ticks_msec()
	var header: PackedStringArray = PackedStringArray(["", ""])
	for carrier_card in _columns:
		header.append(String(carrier_card.id))
	var lines: PackedStringArray = PackedStringArray()
	lines.append("| %s |" % " | ".join(header.slice(1)))
	var rule: PackedStringArray = PackedStringArray()
	for n in header.size() - 1:
		rule.append("---")
	lines.append("| %s |" % " | ".join(rule))
	var silent: int = 0
	for card in cards:
		var row: PackedStringArray = PackedStringArray([String(card.id)])
		for carrier_card in _columns:
			var cell: String = NOT_THERE if _payload_pulse(carrier_card) and not _lands(card) else _cell(card, carrier_card)
			if cell == SILENT:
				silent += 1
			row.append(cell)
		lines.append("| %s |" % " | ".join(row))
	print("\n%s × carriers (%s works, %s wasted, %s silent no-op), %d ✗, %d ms:\n%s\n" % [title, WORKS, WASTED, SILENT, silent, Time.get_ticks_msec() - started, "\n".join(lines)])


## The cell of `card` on `carrier_card`: W, ✓ (some scene of its probe shows a change), ✗ (and a
## failure), or ? (no probe, a failure).
func _cell(card: SpellComponent, carrier_card: CarrierCard) -> String:
	var scenes: Array[Dictionary] = _scenes_of(card)
	if scenes.is_empty():
		check(false, "no probe for %s (the card `%s`): add a scene for it" % [_what(card), card.id])
		return NO_PROBE
	if reach(carrier_card) < 0.0 or (not ONLY_CARRIER.is_empty() and String(carrier_card.id) != ONLY_CARRIER):
		return NO_PROBE
	var names: PackedStringArray = PackedStringArray()
	for scene in scenes:
		names.append(scene["name"])
		var casts: Array = _casts(card, carrier_card, scene, false)
		var compiled: CompiledStaff = _compiler.compile_staff(casts[0], _staff)
		if compiled.wasted.has(int(casts[2])):
			# The other way round: forced on, a wasted card must still change nothing.
			for forced in scenes:
				if _changes(card, carrier_card, forced, true):
					check(false, "`%s` on `%s` is listed as wasted but changes the cast (scene: %s)" % [card.id, carrier_card.id, forced["name"]])
					break
			return WASTED
		if _changes(card, carrier_card, scene, false):
			return WORKS
	check(false, "`%s` on `%s` does nothing and is not listed as wasted (scene: %s)" % [card.id, carrier_card.id, "; ".join(names)])
	return SILENT


## True when the cast with `card` on `carrier_card` writes another trace in `scene` than the cast without
## it. `forced` compiles both with `StaffCompiler.keep_wasted`, so what the waste table would drop
## is kept and the runtime alone decides what it does.
func _changes(card: SpellComponent, carrier_card: CarrierCard, scene: Dictionary, forced: bool) -> bool:
	StaffCompiler.keep_wasted = forced
	var casts: Array = _casts(card, carrier_card, scene, forced)
	var with: Array[StringName] = casts[0]
	var without: Array[StringName] = casts[1]
	var seconds: float = minf(carrier_card.wind_up + carrier_card.lifetime + AFTER_LIFE, LONGEST)
	if scene.get("repeat", false):
		# Long enough for the second cast to land (its delay is every carrier's cooldown).
		var plain: CompiledStaff = _compiler.compile_staff(without, _staff)
		var delay: float = plain.casts[0].delay if not plain.is_empty() else 0.0
		seconds = minf(delay + carrier_card.wind_up + carrier_card.lifetime + AFTER_LIFE, LONGEST)
	var key: String = "%s|%s|%s|%s|%s" % [carrier_card.id, scene["name"], ",".join(PackedStringArray(without)), seconds, forced]
	var before: PackedStringArray
	if _baselines.has(key):
		before = _baselines[key]
	else:
		before = _run(without, carrier_card, scene, seconds)
		_baselines[key] = before
	var after: PackedStringArray = _run(with, carrier_card, scene, seconds, before)
	StaffCompiler.keep_wasted = false
	if after != before and EXPLAIN:
		print("%s on %s (%s%s): %s" % [card.id, carrier_card.id, scene["name"], ", forced" if forced else "", _first_difference(before, after)])
	return after != before


## The cards of the cast with `card` and of the same cast without it, and the slot of `card` in the
## first, as [with, without, slot]. `forced` (a wasted card forced on): a modifier of numbers only
## is swapped for a copy of its costs, so both casts pay them (a slower cast is no effect).
func _casts(card: SpellComponent, carrier_card: CarrierCard, scene: Dictionary, forced: bool) -> Array:
	var with: Array[StringName] = []
	var without: Array[StringName] = []
	var extra: Array[StringName] = _extra_cards(scene)
	if carrier_card.carrier == &"pulse" and _lands(card):
		# The card lands with the scene's cards, and the Pulse card after them: round the caster,
		# round the wizard's body that cast a payload, or round the shot that hit and flies on.
		if carrier_card.id == BODY_COLUMN:
			with.append_array(_body_prefix)
			without.append_array(_body_prefix)
		elif carrier_card.id == ON_IT_COLUMN:
			var prefix: Array[StringName] = _bearer_shooter_prefix if scene.get("shooter", false) else _bearer_prefix
			with.append_array(prefix)
			without.append_array(prefix)
		for cards: Array[StringName] in [with, without]:
			cards.append_array(extra)
		var slot: int = with.size()
		with.append(card.id)
		var plain: StringName = _costs_of(card) if forced else _plain_of(card)
		if plain != &"":
			without.append(plain)
		with.append(_pulse.id)
		without.append(_pulse.id)
		return [with, without, slot]
	var tail: Array[StringName] = [carrier_card.id]
	if card is TriggerBase:
		with.append(card.id)
		with.append_array(extra)
		with.append_array(tail)
		with.append(_payload.id)
		if scene.has("stand_in"):
			for trigger in _triggers:
				if trigger.event == int(scene["stand_in"]):
					without.append(trigger.id)
					break
		without.append_array(extra)
		without.append_array(tail)
		without.append(_payload.id)
	elif card is MulticastBase:
		with.append(card.id)
		for n in 1 if _one_carrier else 1 + (card as MulticastBase).extra_draws:
			with.append_array(tail)
			without.append_array(tail)
	else:
		with.append(card.id)
		var plain: StringName = _costs_of(card) if forced else _plain_of(card)
		if plain != &"":
			without.append(plain)
		with.append_array(extra)
		without.append_array(extra)
		with.append_array(tail)
		without.append_array(tail)
	return [with, without, 0]


## True when `card` is played on a Pulse with the Pulse card after it: a modifier or an infusion (a trigger or a multicast
## is played on the Pulse card's own column as on any carrier card's).
static func _lands(card: SpellComponent) -> bool:
	return card is ModifierBase or card is ElementBase


## True when `carrier_card` is the stand-in of a Pulse in a payload (`on it`, `on its body`).
static func _payload_pulse(carrier_card: CarrierCard) -> bool:
	return carrier_card.id == ON_IT_COLUMN or carrier_card.id == BODY_COLUMN


func _scenes_of(card: SpellComponent) -> Array[Dictionary]:
	var scenes: Array[Dictionary] = []
	if card is ModifierBase:
		scenes.assign(behaviour_scenes((card as ModifierBase).behaviour))
	elif card is TriggerBase:
		scenes.assign(event_scenes((card as TriggerBase).event))
	elif card is ElementBase or card is MulticastBase:
		scenes.append(LINE)
	return scenes


func _what(card: SpellComponent) -> String:
	if card is ModifierBase:
		return "the behaviour %s" % ModifierBase.Behaviour.keys()[(card as ModifierBase).behaviour]
	if card is TriggerBase:
		return "the event %s" % TriggerBase.Event.keys()[(card as TriggerBase).event]
	return "the kind %s" % card.kind()


## The cards a scene adds to both casts: a modifier of the behaviour it asks for (`with`), the
## one that adds shots (`more_shots`), the infusion that reacts with the target's status (`status`).
func _extra_cards(scene: Dictionary) -> Array[StringName]:
	var extra: Array[StringName] = []
	extra.assign(scene.get("with_cards", []))
	if scene.has("with"):
		for modifier in _modifiers:
			if modifier.behaviour == int(scene["with"]):
				extra.append(modifier.id)
				break
	if scene.get("more_shots", false):
		for modifier in _modifiers:
			if modifier.shot_add > 0:
				extra.append(modifier.id)
				break
	if scene.get("status", false):
		var row: ReactionRow = _reaction()
		if row != null:
			extra.append(row.element_id)
	return extra


## The first reaction of the table whose infusion is a card.
func _reaction() -> ReactionRow:
	for row: ReactionRow in CombatScript.REACTIONS.rows:
		if _registry.call("get_resource", &"spells", row.element_id) != null:
			return row
	return null


## The id of the copy of `card` with no behaviour (put on the shelf), or &"" when leaving the card
## out is the same: a modifier of numbers only, or one whose numbers change nothing a cast shows.
func _plain_of(card: SpellComponent) -> StringName:
	var modifier := card as ModifierBase
	if modifier == null or modifier.behaviour == ModifierBase.Behaviour.NONE:
		return &""
	if is_equal_approx(modifier.damage_mult, 1.0) and is_equal_approx(modifier.speed_mult, 1.0) and is_equal_approx(modifier.radius_mult, 1.0) and modifier.shot_mult == 1 and modifier.extra_pierce == 0 and is_equal_approx(modifier.spread_mult, 1.0) and is_equal_approx(modifier.lifetime_mult, 1.0) and modifier.lifetime_base <= 0.0 and modifier.lifetime_most <= 0.0 and is_zero_approx(modifier.wind_down_add):
		return &""
	var id: StringName = StringName("%s~plain" % modifier.id)
	if not _shelf.extra.has(id):
		var plain := modifier.duplicate() as ModifierBase
		plain.id = id
		plain.behaviour = ModifierBase.Behaviour.NONE
		plain.behaviour_strength = 0.0
		plain.behaviour_reach = 0.0
		_shelf.extra[id] = plain
	return id


## For a wasted card forced on: the id of a copy of `card` that keeps only what it costs (more
## mana, a slower cast, less damage) for a modifier of numbers only; `_plain_of` for any other card.
func _costs_of(card: SpellComponent) -> StringName:
	var modifier := card as ModifierBase
	if modifier == null or modifier.behaviour != ModifierBase.Behaviour.NONE:
		return _plain_of(card)
	var id: StringName = StringName("%s~costs" % modifier.id)
	if not _shelf.extra.has(id):
		var costs := modifier.duplicate() as ModifierBase
		costs.id = id
		costs.damage_mult = minf(modifier.damage_mult, 1.0)
		costs.stagger_mult = 1.0
		costs.wind_down_mult = maxf(modifier.wind_down_mult, 1.0)
		costs.wind_up_mult = maxf(modifier.wind_up_mult, 1.0)
		costs.speed_mult = 1.0
		costs.radius_mult = 1.0
		costs.lifetime_mult = 1.0
		costs.lifetime_most = 0.0
		costs.wind_down_add = maxf(modifier.wind_down_add, 0.0)
		costs.spread_mult = 1.0
		costs.shot_mult = 1
		costs.extra_pierce = 0
		_shelf.extra[id] = costs
	return id


## Casts `cards` once (or for the whole run, `repeat`) in the scene for `carrier_card` and returns the trace,
## up to its first difference from `expect` (the whole trace when there is none).
func _run(cards: Array[StringName], carrier_card: CarrierCard, scene: Dictionary, seconds: float, expect: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var world: World = _make_world(scene.get("cooldown", 0.0))
	# Stop at the first difference: the cell is ✓ then.
	world.expect = expect
	var r: float = reach(carrier_card)
	world.add_wizard(cards)
	if not _relics.is_empty():
		# A graft's cell (run loop RL7a): the relic's cards on the wizard's casts.
		world.wizard.caster.set_relics(_relics)
	world.add_ally(ALLY_AT)
	# On it is cast where `on hit`'s shot hits: always a target on the line for it.
	if scene.get("line", false) or _cast_by_a_hit(carrier_card):
		# A weak target has 0.01 health: any hit kills it, a speck's too (an atom's 0.3).
		var target: Node2D = world.add_enemy(&"A", Vector2(r, 0.0), WEAK_HEALTH if scene.get("weak", false) else World.HEALTH)
		if _cast_by_a_hit(carrier_card):
			# On it: the ring where the shot hit spares the target it starts on (as every payload
			# spares the body it starts touching), so one more stands beside it, in its reach.
			world.add_enemy(&"N", Vector2(r, 24.0), WEAK_HEALTH if scene.get("weak", false) else World.HEALTH)
		if scene.get("status", false):
			var row: ReactionRow = _reaction()
			if row != null:
				world.combat.apply_status(world.table.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY), target, row.status_id, 30.0, 1.0)
	if scene.get("back", false):
		world.add_enemy(&"K", Vector2(-BACK_AT, 0.0))
	if scene.get("crowd", false):
		world.add_enemy(&"C", Vector2(r + CROWD, 0.0))
		world.add_enemy(&"D", Vector2(r, CROWD))
		world.add_enemy(&"F", Vector2(r, -CROWD))
	if scene.get("friend_post", false):
		var fenced: Array[StringName] = [&"fence", &"rune"]
		# A lingering shot slows down to where it hangs, short of its full flight.
		var hangs: float = maxf(carrier_card.speed * carrier_card.lifetime * 0.7, r)
		world.add_courier(Vector2(hangs + 60.0, 28.0), fenced, Vector2.UP, COURIER_STEP)
		world.add_enemy(&"P", Vector2(hangs + 30.0, 0.0))
	if scene.get("apart", false):
		# One beside the wizard too: a Swap brings its target there.
		for body: Node2D in [world.add_enemy(&"O", Vector2(r, 76.0)), world.add_enemy(&"Q", Vector2(0.0, -76.0)), world.body_named(&"N")]:
			var row: ReactionRow = _reaction()
			if row != null and body != null:
				world.combat.apply_status(world.table.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY), body, row.status_id, 30.0, 1.0)
	if scene.get("second", false):
		world.add_enemy(&"B", Vector2(r, SECOND))
	if scene.get("side", false):
		world.add_enemy(&"S", Vector2(r, SIDE), WEAK_HEALTH if scene.get("weak", false) else World.HEALTH)
	if scene.get("worn", false):
		world.wear([&"A", &"N", &"S"])
	if scene.has("wall"):
		var x: float = r * float(scene["wall"])
		world.add_wall(Rect2(x, -80.0, 8.0, 160.0))
		if scene.get("behind", false):
			world.add_enemy(&"G", Vector2(r + 8.0, float(scene.get("behind_y", 0.0))))
	if scene.get("shooter", false):
		var shot: Array[StringName] = [_shot.id]
		world.add_enemy(&"E", Vector2(r + SHOOTER_BEHIND, 0.0), World.HEALTH, shot, Vector2.LEFT, true)
	if Carriers.of(carrier_card.carrier).has(CarrierTraits.GATE):
		# A carrier that opens a way through (a portal) acts on what goes through it: a teammate
		# sends a plain shot into it a moment after the cast.
		var shot: Array[StringName] = [_shot.id]
		world.add_courier(COURIER_AT, shot, COURIER_AT.direction_to(Vector2(COURIER_AIM, 0.0)), COURIER_STEP)
	if Carriers.of(carrier_card.carrier).has(CarrierTraits.GRANTS):
		# A carrier that gives its cards to the shots it lets go (a field) acts on what comes into
		# it: a teammate sends a plain shot into it, aimed on at the target on the line.
		var shot: Array[StringName] = [_shot.id]
		world.add_courier(FIELD_COURIER_AT, shot, FIELD_COURIER_AT.direction_to(Vector2(r, 0.0)), COURIER_STEP)
	if STRUCK_CARRIERS.has(carrier_card.carrier):
		var shot: Array[StringName] = [_shot.id]
		world.add_courier(Vector2(r, -STRIKER_FAR), shot, Vector2.DOWN, STRIKER_STEP, STRIKER_AGAIN)
	if scene.get("hurt", false):
		for step in HURT_STEPS:
			world.hurt_wizard_at(step, 1)
	if scene.get("shooter", false) and _cast_by_a_hit(carrier_card):
		# On it: the shooter's shots end on the target their shot hits, so none comes
		# near the wizard; cast at once, the shot that hit flies on through them.
		world.press()
	elif scene.get("shooter", false):
		# A carrier that leans back first (a swing) is cast that much sooner.
		world.press_when_shot_within(r + SHOT_NEAR + carrier_card.wind_up * _shot.speed)
	else:
		world.press(scene.get("repeat", false))
	for step: int in scene.get("again", []):
		world.press_at(step)
	for step: int in scene.get("other", []):
		world.cast_other_at(step)
	if scene.get("step_back", false):
		var from: int = ceili(carrier_card.wind_up / World.STEP) + 1
		world.walk_at(from, from + ceili(STEP_BACK_SECONDS / World.STEP), Vector2.LEFT)
	if Carriers.of(carrier_card.carrier).has(CarrierTraits.UNDER):
		# One steered under the ground is steered a little: how fast it goes shows in where it comes up.
		world.walk_at(UNDER_WALK.x, UNDER_WALK.y, Vector2.RIGHT)
	if scene.get("circling", false):
		var watch: Callable = _watch_circling.bind(world)
		for step in range(0, int(ceilf(seconds / World.STEP)), World.SAMPLE_EVERY):
			if not world.at_step.has(step):
				world.at_step[step] = []
			(world.at_step[step] as Array).append(watch)
	world.run(seconds, 0.0 if not scene.get("repeat", false) else seconds)
	var trace: PackedStringArray = world.trace
	world.free_all()
	return trace


## The `circling` scene's lines: each of the wizard's shots that circles (its motion is the
## manager's orbit), and the way each beam points, in whole degrees.
func _watch_circling(world: World) -> void:
	var projectiles: World.ProjectilesScript = world.projectiles
	for slot in projectiles._high:
		if projectiles.is_alive(slot) and projectiles.get_actor_of(slot) == world.wizard.id and projectiles._motion[slot] == World.ProjectilesScript.MOTION_ORBIT:
			world._put("circling %s" % world._node(projectiles.get_tag_of(slot)))
	var beams: CarrierBeam = CarrierBeam.of(world.spells)
	for at in beams.beam_slots():
		if beams.beam_on(at) and beams.beam_point_count(at) >= 2:
			var way: Vector2 = beams.beam_point(at, 1) - beams.beam_point(at, 0)
			world._put("beam %s points %d" % [world._who(beams.beam_caster(at)), roundi(rad_to_deg(DMath.angle(way)))])


## True for the columns whose payload a shot's hit fires (on it): a target always
## stands on the line for that shot.
static func _cast_by_a_hit(carrier_card: CarrierCard) -> bool:
	return carrier_card.id != BODY_COLUMN and _payload_pulse(carrier_card)


## The world a cast runs in.
## A world whose wizard's staff is the test's, with `cooldown` seconds of its own (a scene's).
func _make_world(cooldown: float = 0.0) -> World:
	if cooldown <= 0.0:
		return World.new(root, _shelf, _staff)
	var cooled := _staff.duplicate() as StaffBase
	cooled.cooldown = cooldown
	return World.new(root, _shelf, cooled)


static func _first_difference(a: PackedStringArray, b: PackedStringArray) -> String:
	for n in mini(a.size(), b.size()):
		if a[n] != b[n]:
			return "line %d: '%s' / '%s'" % [n, a[n], b[n]]
	return "lengths %d / %d" % [a.size(), b.size()]
