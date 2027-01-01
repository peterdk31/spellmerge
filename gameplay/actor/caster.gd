class_name Caster
extends ActorComponent
## The caster (actors G4, docs/milestones/M2-actors.md, "The components"): an actor's staffs and
## mana. It has 1-4 buttons (`staff_count`, a wizard's hands), each a `StaffBase` (`staffs`, one per
## button; a button without one is `staff`; a rolled staff's is made of its stack's numbers,
## `ItemStack.as_staff`, run loop RL5a, so it casts by them and compiles apart from its look's) and a
## row of card ids, or none: an empty hand
## (`empty_hands`, items I2) holds no staff, no cards and no mana, casts nothing and is never put
## on show while another hand holds a staff (`holds`). `set_staff(at, cards)` builds one and
## installs it in `Spells` under the actor's caster number (`number`). `current` is the staff on
## show (living staffs H3): the one pressed or held last, set before it casts, so the cast leaves
## from that staff's tip (`tip`, `Actor.muzzle_position`); a change sends `staff_shown` (living
## staffs H4: Feel's poof). Every staff has its own mana pool (owner, 2026-11-01), sized by the
## staff (`StaffBase.max_mana`, `mana_regen`) and full when the actor is set up: `mana_of(at)`,
## `max_mana_of(at)`. Every step each pool gets mana back (its staff's regen a second, × `regen_scale`, and what
## siphon on that staff's shots refunds, up to its staff's maximum), it tells the systems where the actor is and aims when it moved, turned or showed
## another staff (the projectile manager's anchor for its orbits at the body, Spells' aim from the
## staff tip for its beams; sent again before each cast), and casts the staffs
## the intent asks for: a staff pressed this step, or held while it holds no sustained (`hold`)
## card on (then only a new press casts, which switches it off). `cast(at)` casts from the staff
## tip (`Actor.muzzle_position`, clipped to walls from the feet) along the actor's aim with that
## staff's free mana (`free_mana(at)`: its pool minus what its sustained cards hold) and pays what
## Spells took from that pool, then sends `actor_cast` (any actor's cast, for visual reactions). A
## cast that winds up (docs/milestones/cast-timing.md) starts there and leaves later; its mana is
## paid then (`mana_spend_requested`).
##
## A body in the air casts nothing until it lands (the owner, 2026-12-01; a jump, `Actor.is_airborne`):
## a press up there is kept, and a held button's repeat while the button stays down (let go before
## the landing, it asks for nothing: the owner, 2026-12-01) (`_waits`: one a staff, in the order asked,
## nothing paid; a new press still sets off the staff's live `on recast` carriers at once, as a press
## of a busy staff does, and what they fire from the body waits as its payloads do), and made on the
## floor once its staff is free (`_cast_waiting`): the step after the landing, so after the landing's own strike,
## blast and `on expire`, and after what Spells kept for the landing (a cast wound up, the body's
## payloads). One that is a Leap takes off again, and the rest wait for that landing. They end with
## the body going down, a hand emptied or its staff built again, and a new driver ends the old one's.
## A staff is not ready in the air (`cast_ready`), so an AI presses nothing up there.
##
## A staff whose sigil summons (`SigilBase.summons`; the owner, 2026-12-04) is never cast by its holder
## (`may_cast`): its press only puts it on show, and `cast_ready` and `next_cast_sense` say so to an AI
## (a wind-up or sustained card of it on as the sigil goes on ends: `_set_souls`). It
## asks for a soul every sigil's `amount` seconds (`_step_souls`), which gameplay/ai's Entities makes and
## steps (gameplay/ai/README.md, "Souls"), and sends them away when it leaves the hand, loses the sigil
## or is built again (`_end_souls`). Its souls share its one pool and cooldown (the owner, 2026-12-04):
## a soul's Caster is told its holder's hand (`share_pool`), pays its casts from that hand's pool and
## waits on that hand's cooldown, in turn with the staff's other souls (`pool_wait`, `pool_took`,
## `SoulTurns`), so the HUD's bar of that staff drains as they cast.
##
## **A copied spell** (a staff whose sigil copies, `SigilBase.copies`; the owner, 2026-12-24): the staff's
## own cards (`cards_of`) are asleep and it is built of the cards of a foe's last cast instead (`_copied`,
## `copied_spell`; `Spells.last_cast`), on its own staff, at its holder's relics, size and damage: a spell
## its holder casts. The foe is the closest one within the sigil's reach and in sight that has cast
## (`_nearest_spell`), looked for once someone has cast, and every COPY_HOLD seconds for one that came
## closer (`_step_copies`: a number compared a step, a look every COPY_EVERY seconds at most). A spell taken
## stays COPY_HOLD at least (its staff may say longer: `StaffBase.copies_for`), and a press casts the one held, so what its holder sees is what it casts. With
## no such foe it keeps the spell it holds; holding none
## yet, a press fizzles, free. A staff busy with a cast, or one whose oldest shots a new build would end,
## changes once it is not. A copy is never copied (`CompiledStaff.copied`). The souls of a staff that
## copies cast what it holds. A spell dearer than the staff's whole pool is
## passed over. Off its hand, or without the sigil, the staff forgets the spell.
##
## For an AI: `cast_ready(within)` says the next cast can leave within that many seconds with the
## mana there (so a telegraph always comes true), `next_cast_mana`, `next_cast_reach` and
## `next_cast_radius` size its telegraph. For a seat: `cast_done` and `staff_built` are what the
## player's controller turns into the HUD's events (its `spell_cast` waits for the cast to leave, `cast_left`); `cards_of`, `plan_of`.
##
## Compiled staffs are shared by every caster: one cache keyed by the Spells, the staff and the
## cards, so a crowd of one enemy type compiles its staff once, and a wizard who builds a row
## back gets the same compiled staff.
##
## The caster number (`number`) is the actor's id (`Actor.open_caster_number` opens its caster
## in Spells when the actor enters the tree, and closes it when it leaves; actors G3b).
##
## Nothing here allocates in `step`.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")

## The most staffs an actor has (one per button).
const MAX_STAFFS: int = SpellLimits.STAFFS
## Compiled staffs kept before the cache starts over (a builder makes a new row on every edit).
const CACHE_SIZE: int = 256
## A waiting cast's staff and what it was asked with (`_waits`).
const WAIT_STAFF: int = 0xff
const WAIT_OWN: int = 1 << 8
## It was pressed in the air (a press edge, `cast`'s `pressed`): kept whatever the button does after.
## Without it (and not WAIT_OWN) the cast is a held button's repeat, kept only while it is held.
const WAIT_PRESSED: int = 1 << 9
## The most seconds a sigil's clock counts (`_kill_since`, `_move_since`, `_still_for`, `_beat_since`):
## past every condition's amount (`SigilBase.AMOUNTS`), and where each starts.
const SIGIL_CLOCK_MOST: float = 60.0
## How long a soul's wind-up that waits for its body to land keeps its staff busy, a step at a time
## (`_pool_busy`): any time above 0 holds the other souls until it leaves.
const SOUL_WIND_BUSY: float = 0.001
## The least seconds between two looks for a spell to copy when someone has cast (`_step_copies`; a press
## looks at once).
const COPY_EVERY: float = 0.2
## Seconds a staff that copies keeps a spell before it takes another, long enough to see it and cast it
## among several foes; and how long until it looks again for a foe that came closer with no one casting.
const COPY_HOLD: float = 1.0

## Its own signals. They are an object's that is no Node, so a step may send and connect them on the
## tick's thread, which the engine refuses of a Node in the tree (gameplay/actor/README.md, "A body's
## own signals"). Each is read through the property of its name below (`cast_done.emit(...)`,
## `cast_done.connect(...)`), never by name on the node; the script's own sends go to the object itself
## (`_signals.<name>.emit(...)`: no call of the getter).
class Signals extends RefCounted:
	## A staff was cast (`cast`, as it is pressed; a wound-up cast leaves later, `cast_left`): from
	## `origin` along `direction`. Sent before `actor_cast`.
	signal cast_done(at: int, origin: Vector2, direction: Vector2)
	## Staff `at` was built (`set_staff`): `cards_of(at)` and `plan_of(at)` say what it is now.
	signal staff_built(at: int)


## Not state: the object of its signals (`Signals`), made with it and kept for as long as it lives; a
## listener's connection is to that object.
var _signals: Signals = Signals.new()
var cast_done: Signal:
	get:
		return _signals.cast_done
var staff_built: Signal:
	get:
		return _signals.staff_built

## How many staffs (1-4): a wizard has four, an enemy one.
@export_range(1, 4) var staff_count: int = 1
## The staff of a button with none in `staffs` (its slots, wind-up, cooldown and mana pool);
## without one a staff has 4 slots, adds no wind-up or cooldown of its own and has StaffBase's default
## pool.
@export var staff: StaffBase = null
## The staff of each button (a player's four heads); shorter or null entries fall back to `staff`.
@export var staffs: Array[StaffBase] = []
## The card ids built into each staff when the actor is ready (a list per staff).
@export var start_cards: Array = []
## Slots its first staff has past its own (connected biomes CB11, decision 24: an elite's extra card,
## the first of its first staff's start cards; `hold_staffs`). 0 for every other body.
var extra_slots: int = 0
## The buttons that hold no staff (a bit each, 1 << button): an empty hand (items I2). Set before
## the actor is ready (`PlayerController.seat_wizard`). An actor with an `Inventory` (items I3) is
## made with its staffs here, which the inventory then owns: it changes a hand's cards with
## `set_staff`, and nothing else does.
var empty_hands: int = 0
## The staff on show: the one pressed or held last (0 at the start).
var current: int = 0
## The number the actor casts under in Spells (and is the anchor of in the projectile manager),
## -1 while it has none (out of the tree, or no actor id): the actor's `id` (actors G3b).
var number: int = -1

## Not state: the compiled staffs' cache (core/sim/README.md).
const DERIVED: Array[StringName] = [&"shown_copy", &"shown_copy_of", &"_found_of", &"_passed", &"_signals", &"_cache", &"_trials", &"_held_scratch", &"_effects", &"_due_builds", &"_near", &"_near_at", &"_near_radii"]

## The cards of the spell a staff of its copied last, as it casts them, for its look (`BodyView.copied`): none
## while no staff of it holds one. A new list each time, never changed.
var shown_copy: Array[StringName] = []
## Whose spell it took that from (an actor id; -1: nobody's, or not known since a snapshot), for looks.
var shown_copy_of: int = -1
## Whose spell the last look for one found (`_nearest_spell`: scratch).
var _found_of: int = -1
## Whether that look passed over the closest foe's spell (scratch).
var _passed: bool = false

## Every compiled staff, by "spells id|staff id|cards".
static var _cache: Dictionary = {}
## The builds an AI only tried (`sense_of_build`, items I9), kept apart so trying never starts the
## staffs' own cache over; by the same key, CACHE_SIZE at most.
static var _trials: Dictionary = {}
## One float32, to round a value as a pool holds it (`_as_held`).
static var _held_scratch: PackedFloat32Array = PackedFloat32Array([0.0])
## The foes a look for a spell to copy found (`_nearest_spell`: scratch, emptied after each).
static var _near: Array[Node2D] = []
static var _near_at: PackedVector2Array = PackedVector2Array()
static var _near_radii: PackedFloat32Array = PackedFloat32Array()

## Not state: what its holder's relics do (`RelicEffects`, run loop RL7c), worked out from the relics it wears
## (handed by its own body's Inventory, `set_relic_effects`; `set_relics` by hand; `rebuild_derived` reads
## its relic slots again: only a worn relic does anything). Its part is the relics that shape spells (RL7a), which Spells is told (`Spells.sense_relics`)
## and compiles with (`Spells.relics_of`), and their key, which its compile caches key on.
var _effects: RelicEffects = RelicEffects.new()

## The card ids of each staff, `slots` long (`&""` is an empty slot), and whether it can cast.
var _cards: Array = []
## The levels of each staff's cards by slot, as long as its `_cards` (run loop RL6a, `CardLevels`; 1 for
## an empty slot): a PackedInt32Array a staff.
var _levels: Array = []
## The mana each staff holds now, by button (`mana_of`).
var _mana: PackedFloat32Array = PackedFloat32Array()
var _has_build: PackedByteArray = PackedByteArray()
## The staffs whose last cast was the body's own (`cast`'s `own`), by bit: their wind-ups outlast a
## change of driver.
var _own_winds: int = 0
## True once the start cards were built (the first attach).
var _built: bool = false
## True once a staff or its cards changed after the start cards were built (`set_staff`,
## `replace_staffs`): the caster is no longer as its scene and data made it (`at_rest`, props W2).
var _edited: bool = false
## The plain staff used when `staff` is null.
var _plain: StaffBase = null
## The sigils each hand's staff holds (staff-language L4, `set_sigils`): by hand, their ids, what each
## waits for (`SigilBase.when`) and its amount, in the order put on. A staff with any casts by itself
## while one holds (`_auto_cast`). State: a snapshot keeps them.
var _sigil_ids: Array = []
var _sigil_whens: Array = []
var _sigil_amounts: Array = []
## Those of each hand's sigils that shape its staff's spells (`SigilBase.shapes`), a list of them by hand: what
## `_shaping_of` makes its builds with. State.
var _sigil_shapes: Array = []
## The hands whose staff holds a sigil, a bit each (1 << hand): set with the sigils (`set_sigils`). The
## sigils' clocks below run only while it is not 0, and stand at their start while it is.
var _sigil_bits: int = 0
## The sigils' clocks (docs/milestones/run-loop.md, "Sigils found, and new conditions"), seconds of the
## simulation's own time (`step`'s delta), at most SIGIL_CLOCK_MOST: since the body's last kill
## (`enemy_died`'s killer, for `kill`), since the last move its spell made ended (`caster_move_finished`,
## for `move`), how long it has stood where it is (`still`; `_still_from` is where its last step found
## it) and, by hand, since that staff last cast by itself (`beat`). State: hashed and snapshotted.
var _kill_since: float = SIGIL_CLOCK_MOST
var _move_since: float = SIGIL_CLOCK_MOST
var _still_for: float = 0.0
var _still_from: Vector2 = Vector2.INF
var _beat_since: PackedFloat64Array = PackedFloat64Array()
## Where its own move began since its last step, for a staff that stays behind (`_step_left_behind`): its
## hand, its staff's tip (as a cast of it leaves, `_origin`) and its aim. INF for none. State.
var _left_hand: Vector2 = Vector2.INF
var _left_tip: Vector2 = Vector2.INF
var _left_aim: Vector2 = Vector2.ZERO
## The seconds it still rests (`rest`).
var _rest_left: float = 0.0
## The hands whose staff holds a sigil that summons (`SigilBase.summons`, a bit each, 1 << hand): its
## holder cannot cast it (`may_cast`), and it calls a soul every `_soul_every[hand]` seconds
## (`_soul_since`, its clock: the simulation's own time, state, at most SIGIL_CLOCK_MOST). Set with the
## sigils (`set_sigils`).
var _soul_bits: int = 0
var _soul_every: PackedFloat32Array = PackedFloat32Array()
var _soul_since: PackedFloat64Array = PackedFloat64Array()
## Whose turn it is among the souls casting each summoning hand's staff (`SoulTurns`): they share that
## hand's pool and cooldown (`pool_wait`, `pool_took`). State: hashed and snapshotted.
var _soul_turns: SoulTurns = SoulTurns.new()
## The hands whose staff holds a sigil that copies (`SigilBase.copies`, a bit each), how far off each
## looks for a foe, and the spell each holds (null: none yet). Set with the sigils (`set_sigils`).
var _copy_bits: int = 0
var _copy_reach: PackedFloat32Array = PackedFloat32Array()
var _copied: Array[CompiledCast] = []
## The casts it had seen at its last look (`Spells.casts_told`; -1: look anew), the
## seconds before the next may come, and those since that look.
var _copy_seen: int = -1
var _copy_wait: float = 0.0
var _copy_age: float = 0.0

## Other bodies, kept as who they are: the holder whose staff's pool and cooldown a soul casts from.
const REFS: Array[StringName] = [&"pool_holder"]
## A soul's (gameplay/ai/README.md, "Souls"; the owner, 2026-12-04): the body whose staff it casts a copy
## of, and that staff's hand (`share_pool`). Its casts are paid from that staff's one pool and keep that
## staff's one cooldown busy, as the holder's own casts would, and it casts only in its turn among the
## staff's souls (`SoulTurns`): so a staff's souls together cast it about as often as its holder could.
## Its own pool is not used. Null and -1 for every other body.
var pool_holder: Actor = null
var pool_hand: int = -1
## × every staff's mana back a second (`StaffBase.mana_regen`), whatever staff a hand holds now or is
## given later: a seat's wizard's tome rank (meta progression MP10, `WizardSection.STAFF_REGEN`, set by
## Player as it stands the wizard). 1 for every other body.
var regen_scale: float = 1.0
## The sigils each staff of an enemy's or a prop's data names (`StaffCards.sigils`, by button), put
## on its hands as the actor enters play.
var start_sigils: Array = []
## By button: the levels of `start_cards` by slot (run loop RL6a: a PackedInt32Array a staff, a loadout's
## hands' through `Inventory.hand_levels`; none, or a button past it: every card at the first level).
var start_levels: Array = []
## The element cards its staffs are lent (`lend`), the first raised first, each with its place among
## them on a staff, and the staffs (a bit each) still to be
## built again for it: busy ones, till their cast is out (`_take_lent`). A staff's own cards (`_cards`)
## never change for it, so nobody takes a lent card out of a staff.
var lent: Dictionary[StringName, int] = {}
var _lent_due: int = 0
## Those staffs' builds with what is lent, kept while they wait for it (`_take_lent`).
var _due_builds: Dictionary[int, CompiledStaff] = {}
## What `_push_place` sent last: the feet, aim and staff on show it was worked out from (INF feet:
## send at the next step), the anchor and the staff tip it sent.
var _placed_feet: Vector2 = Vector2.INF
var _placed_aim: Vector2 = Vector2.INF
var _placed_current: int = -1
var _placed_anchor: Vector2 = Vector2.INF
var _placed_tip: Vector2 = Vector2.INF
## The hand when the place was last sent (what a swing turns round).
var _placed_pivot: Vector2 = Vector2.INF
## The casts asked while a jump had the body in the air, waiting for the landing (the class doc):
## the first `_wait_count`, in the order asked, each its staff, with WAIT_OWN for the body's own cast
## (no driver's, as `cast` was asked) and WAIT_PRESSED for a new press. One a staff. A held button's
## repeat (neither flag) is kept only while the button is down (`_drop_let_go`; the owner, 2026-12-01).
var _waits: PackedInt32Array = PackedInt32Array()
var _wait_count: int = 0


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	staff_count = clampi(staff_count, 1, MAX_STAFFS)
	_mana.resize(MAX_STAFFS)
	for at in MAX_STAFFS:
		_mana[at] = max_mana_of(at)
	_waits.resize(MAX_STAFFS)
	_cards.resize(MAX_STAFFS)
	_levels.resize(MAX_STAFFS)
	for at in MAX_STAFFS:
		var empty: Array[StringName] = []
		_cards[at] = empty
		_levels[at] = PackedInt32Array()
	_has_build.resize(MAX_STAFFS)
	_sigil_ids.resize(MAX_STAFFS)
	_sigil_whens.resize(MAX_STAFFS)
	_sigil_amounts.resize(MAX_STAFFS)
	_sigil_shapes.resize(MAX_STAFFS)
	_beat_since.resize(MAX_STAFFS)
	_soul_every.resize(MAX_STAFFS)
	_soul_since.resize(MAX_STAFFS)
	_copy_reach.resize(MAX_STAFFS)
	_copied.resize(MAX_STAFFS)
	for at in MAX_STAFFS:
		var sigils: Array[SigilBase] = []
		if at < start_sigils.size() and start_sigils[at] is Array:
			sigils.assign(start_sigils[at])
		set_sigils(at, sigils)


func attach() -> void:
	_open_number()
	# Its relics shape what it builds below (run loop RL7a).
	_sense_relics(true)
	if actor.events != null and not actor.events.mana_refund_requested.is_connected(_on_mana_refund):
		actor.events.mana_refund_requested.connect(_on_mana_refund)
	if actor.events != null and not actor.events.mana_spend_requested.is_connected(_on_mana_spend):
		actor.events.mana_spend_requested.connect(_on_mana_spend)
	# The sigils' `kill` and `move` clocks (`_on_kill`, `_on_move_finished`).
	if actor.events != null and not actor.events.enemy_died.is_connected(_on_kill):
		actor.events.enemy_died.connect(_on_kill)
	if actor.events != null and not actor.events.caster_move_finished.is_connected(_on_move_finished):
		actor.events.caster_move_finished.connect(_on_move_finished)
	if actor.events != null and not actor.events.caster_move_requested.is_connected(_on_move_requested):
		actor.events.caster_move_requested.connect(_on_move_requested)
	if number < 0:
		return
	own_hurtbox()
	if not _built:
		_built = true
		if not holds(current):
			current = first_held()
		for at in staff_count:
			if not holds(at):
				# An empty hand is announced too: its plan is empty (`plan_of`).
				_signals.staff_built.emit(at)
				continue
			var cards: Array[StringName] = []
			if at < start_cards.size() and start_cards[at] is Array:
				for id: Variant in start_cards[at]:
					cards.append(StringName(str(id)))
			set_staff(at, cards, start_levels[at] if at < start_levels.size() and start_levels[at] is PackedInt32Array else PackedInt32Array())
			# A staff it enters play with may wait before its first cast (boss plan OB14).
			var held: StaffBase = staff_of(at)
			if held != null and held.first_wait > 0.0 and actor.spells != null:
				actor.spells.hold_staff(number, at, held.first_wait)
		# The start cards are how it was made, not an edit.
		_edited = false
	else:
		# Back in the tree with a fresh number: the staffs go in again.
		for at in staff_count:
			_install(at)
	_push_place()


func detach() -> void:
	if actor.events != null and is_instance_valid(actor.events) and actor.events.mana_refund_requested.is_connected(_on_mana_refund):
		actor.events.mana_refund_requested.disconnect(_on_mana_refund)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.mana_spend_requested.is_connected(_on_mana_spend):
		actor.events.mana_spend_requested.disconnect(_on_mana_spend)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.enemy_died.is_connected(_on_kill):
		actor.events.enemy_died.disconnect(_on_kill)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.caster_move_finished.is_connected(_on_move_finished):
		actor.events.caster_move_finished.disconnect(_on_move_finished)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.caster_move_requested.is_connected(_on_move_requested):
		actor.events.caster_move_requested.disconnect(_on_move_requested)
	_close_number()


## Mana back, the anchor and the aim to the systems, then the casts the intent asks for.
func step(delta: float) -> void:
	if number < 0:
		return
	if _rest_left > 0.0:
		_step_rest(delta)
	if _soul_bits != 0:
		_step_soul_turns(delta)
	if pool_holder != null:
		_push_pool()
	if actor.is_down() or actor.is_gone():
		# A downed actor (or one that faded out, `FadeAway`) holds no orbit and no beam, and gets no mana back.
		_hold_nothing()
		return
	# `holds` and `staff_of` written out: every body with a caster steps this every tick.
	for at in staff_count:
		if empty_hands & (1 << at) != 0:
			continue
		var base: StaffBase = staffs[at] if at < staffs.size() and staffs[at] != null else _staff_or_plain()
		_mana[at] = minf(_mana[at] + base.mana_regen * regen_scale * delta, base.max_mana)
	if actor.is_polymorphed():
		# A sheep (`Polymorph`) holds and casts nothing either; its staffs rest, and gather mana.
		_hold_nothing()
		return
	if _left_hand.is_finite():
		_step_left_behind()
	if _sigil_bits != 0:
		_step_sigil_clocks(delta)
	if _soul_bits != 0:
		_step_souls(delta)
	if _copy_bits != 0 or pool_holder != null:
		_step_copies(delta)
	if actor.place() != _placed_feet or actor.aim != _placed_aim or current != _placed_current or _placed_pivot != _placed_feet + actor.hand_offset:
		# Only when the body moved, turned or showed another staff: the systems still hold what
		# was sent (performance pass, 2026-10-28).
		_push_place()
	if actor.spells == null:
		return
	var intent: ActorIntent = actor.intent
	if _wait_count > 0:
		_drop_let_go(intent)
		if not actor.is_airborne():
			_cast_waiting()
	if _lent_due != 0:
		_take_lent()
	_auto_cast(intent)
	if (intent.pressed_bits | intent.held_bits) == 0:
		# No button: nothing to cast or show (most steps of most actors).
		return
	for at in staff_count:
		if _has_build[at] == 0:
			# An empty staff casts nothing, but pressing it still puts it on show; an empty hand
			# has nothing to show.
			if intent.is_pressed(at) and holds(at):
				_show(at)
				if _copy_bits & (1 << at) != 0:
					# It holds no spell yet: the press looks for one, or fizzles (`_ready_copy`).
					cast(at)
			continue
		# A held button casts whenever the staff is ready, except while it holds a sustained card:
		# then only a new press casts, which switches it off.
		var pressed: bool = intent.is_pressed(at)
		var held: bool = intent.is_held(at) and not actor.spells.is_holding(number, at)
		if pressed or held:
			# One that stands apart (`Spells.stand_staff`) is not in the hand: two of them that pour would else take turns
			# there each step, and each turn is a poof.
			if not actor.spells.is_standing(number, at):
				_show(at)
			cast(at, pressed)


## The body's hands hold nothing now: no orbit, no beam, no swing, and no cast that waits for a landing.
func _hold_nothing() -> void:
	if actor.projectiles != null:
		actor.projectiles.clear_anchor(number)
	if actor.spells != null:
		actor.spells.clear_aim(number)
	_placed_feet = Vector2.INF
	forget_waits()


# --- An element lent (graveyard GY11) ----------------------------------------------------

## Its staffs take on the element cards `cards` (each with its place among them) wherever they have a
## free place for them (`with_lent`), until others are lent (none: no more). A staff changes between its casts, never
## in one: one that waits for a landing, winds up, holds a sustained carrier or has firings of a cast
## still to leave changes once that is out, so a telegraph always comes true, and its cycle goes on
## where it was. The beams it has burning change at once, each going on as it is
## (`Spells.change_infusions`; the owner, 2026-12-22); whatever has left it (a bolt in the air) keeps
## the elements it was cast with.
func lend(cards: Dictionary[StringName, int]) -> void:
	if cards == lent and cards.keys() == lent.keys():
		return
	lent = cards.duplicate()
	_lent_due = (1 << staff_count) - 1
	_due_builds.clear()


## Every staff that is free takes the lent cards, or lets them go; a busy one waits. The beams they cast
## before change at once, whether their staff is free or not (asked each step while it waits: a cast
## under way may still make one).
func _take_lent() -> void:
	for at in staff_count:
		if _lent_due & (1 << at) == 0:
			continue
		var free: bool = not is_waiting(at) and not actor.spells.is_staff_busy(number, at)
		if holds(at):
			if not _due_builds.has(at):
				_due_builds[at] = _build_of(at)
			var build: CompiledStaff = _due_builds[at]
			if free:
				_install(at, true)
				_signals.staff_built.emit(at)
			actor.spells.change_infusions(number, at, build)
		if free:
			_lent_due &= ~(1 << at)
			_due_builds.erase(at)


## `cards` with the element cards `elements` in their free places, and `card_levels` moved with them:
## [cards, levels]. Before each carrier, in the empty slots between it and the carrier before it (an
## element shapes the next carrier after it): the slots nearest the carrier. With no such slot
## anywhere, but slots free after its cards, in front, its cards that many slots on. Each element takes
## a slot: with too few, the first of `elements` go in and the others wait for one to go. Those that go
## in stand by their places (`elements`' values), so the same ones always make the same spell. A staff with no free place is as it was.
func with_lent(cards: Array[StringName], card_levels: PackedInt32Array, elements: Dictionary[StringName, int]) -> Array:
	var row: Array[StringName] = cards.duplicate()
	var levels: PackedInt32Array = card_levels.duplicate()
	var free := PackedInt32Array()
	var placed: bool = false
	var carries: bool = false
	for slot in row.size():
		if row[slot] == &"":
			free.append(slot)
		elif actor.spells.component_kind(row[slot]) == &"carrier":
			carries = true
			var many: int = mini(elements.size(), free.size())
			var placing: Array[StringName] = _in_place(elements, many)
			for n in many:
				row[free[free.size() - many + n]] = placing[n]
			placed = placed or many > 0
			free.clear()
	if not placed and carries:
		var many: int = mini(elements.size(), free.size())
		var placing: Array[StringName] = _in_place(elements, many)
		for n in range(many - 1, -1, -1):
			var slot: int = row.rfind(&"")
			row.remove_at(slot)
			row.push_front(placing[n])
			if slot < levels.size():
				levels.remove_at(slot)
				levels.insert(0, CardLevels.FIRST)
	return [row, levels]


## The first `many` of `elements`, by their places.
static func _in_place(elements: Dictionary[StringName, int], many: int) -> Array[StringName]:
	var found: Array[StringName] = []
	for card: StringName in elements:
		if found.size() < many:
			found.append(card)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return elements[a] < elements[b])
	return found


# --- Sigils (staff-language L4) ----------------------------------------------------------

## Hand `at`'s staff holds `sigils` (none: casts only when pressed). The Inventory tells it whenever a
## staff with sigils comes onto a hand or its sigils change; an enemy's come from its data.
func set_sigils(at: int, sigils: Array[SigilBase]) -> void:
	if at < 0 or at >= MAX_STAFFS or _sigil_ids.size() <= at:
		return
	var ids: Array[StringName] = []
	var whens: Array[StringName] = []
	var amounts := PackedFloat32Array()
	var shapes: Array[SigilBase] = []
	var every: float = 0.0
	var reach: float = 0.0
	for sigil: SigilBase in sigils:
		if sigil == null or ids.has(sigil.id) or ids.size() >= SigilBase.MOST_A_STAFF:
			continue
		ids.append(sigil.id)
		whens.append(sigil.when)
		amounts.append(sigil.amount)
		if sigil.summons() and (every <= 0.0 or sigil.amount < every):
			every = sigil.amount
		if sigil.copies():
			reach = maxf(reach, sigil.amount)
		if sigil.shapes():
			shapes.append(sigil)
	_set_souls(at, every)
	_set_copies(at, reach)
	_sigil_ids[at] = ids
	_sigil_whens[at] = whens
	_sigil_amounts[at] = amounts
	_set_shapes(at, shapes)
	# A staff's beat counts from when its sigils were put on or changed.
	_beat_since[at] = 0.0
	if ids.is_empty():
		_sigil_bits &= ~(1 << at)
	else:
		_sigil_bits |= 1 << at
	if _sigil_bits == 0:
		_reset_sigil_clocks()
	if number >= 0 and holds(at):
		# The corner panel's row shows its sigils (`plan_of`).
		_signals.staff_built.emit(at)


## The ids of the sigils hand `at`'s staff holds (none for a hand past its staffs).
func sigils_of(at: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if at >= 0 and at < _sigil_ids.size() and _sigil_ids[at] is Array:
		out.assign(_sigil_ids[at])
	return out


## Hand `at`'s staff's spells are shaped by `shapes`: as those change it is built anew, and its souls go (they come back
## casting it as it is now).
func _set_shapes(at: int, shapes: Array[SigilBase]) -> void:
	var was: Array = _sigil_shapes[at] if _sigil_shapes[at] is Array else []
	if was == Array(shapes):
		return
	_sigil_shapes[at] = shapes
	if number >= 0 and holds(at):
		_install(at)
		if not may_cast(at):
			_end_souls(at)


## What its sigils make of staff `at`'s spells (null: nothing), a soul's as its holder's staff's: its empty slots are
## the holder's own, whatever it copies or is lent.
func _shaping_of(at: int) -> StaffShaping:
	if pool_holder != null:
		var pool: Caster = _pool()
		return pool._shaping_of(pool_hand) if pool != null else null
	if not (_sigil_shapes[at] is Array) or (_sigil_shapes[at] as Array).is_empty():
		return null
	var shapes: Array[SigilBase] = []
	shapes.assign(_sigil_shapes[at])
	return StaffShaping.of(shapes, StaffShaping.empty_of(_cards[at], slot_count(at)))


## Hand `at`'s staff calls a soul every `every` seconds (0: it summons none). A hand that stops summoning
## sends its souls away (`entity_end_requested` with the hand as the tag); one that starts counts from 0.
func _set_souls(at: int, every: float) -> void:
	var was: bool = _soul_bits & (1 << at) != 0
	if every > 0.0:
		_soul_bits |= 1 << at
		if not was:
			_soul_since[at] = 0.0
			# Its holder casts it no more: a wind-up of it ends, and its sustained cards go off (built
			# again, as a staff whose build changed), since no press of it could switch them off.
			if number >= 0 and has_staff(at):
				cancel_wind(at)
				if is_holding(at):
					_install(at)
		_soul_every[at] = every
		return
	_soul_bits &= ~(1 << at)
	_soul_every[at] = 0.0
	_soul_since[at] = 0.0
	_soul_turns.clear(at)
	if was:
		_end_souls(at)


## Hand `at`'s souls go (Entities ends them, gameplay/ai/README.md, "Souls").
func _end_souls(at: int) -> void:
	if number >= 0 and actor.events != null:
		actor.events.entity_end_requested.emit(number, at)


## Each step, every hand whose staff summons: its clock on, and at each `_soul_every` a soul asked for
## at the body's feet (`entity_spawn_requested` of kind `SigilBase.SOUL`, lasting until sent away, its
## tag the hand). Entities makes it while its holder has fewer than `SigilBase.MOST_SOULS` out, and
## brings a fallen one back by itself; an ask past the most is let go.
func _step_souls(delta: float) -> void:
	for at in staff_count:
		if _soul_bits & (1 << at) == 0:
			continue
		_soul_since[at] = minf(_soul_since[at] + delta, SIGIL_CLOCK_MOST)
		if _soul_since[at] < _soul_every[at] or not holds(at) or actor.holds_casts():
			# Due while it may cast nothing (`FadeAway`), it is asked for as soon as it may.
			continue
		_soul_since[at] = 0.0
		if actor.events != null:
			actor.events.entity_spawn_requested.emit(number, SigilBase.SOUL, actor.place(), INF, at)


# --- A copied spell (the owner, 2026-12-24) ------------------------------------------------------

## Hand `at`'s staff copies foes within `reach` pixels (0: it casts its own cards). As it starts or stops
## it is built anew, holding no spell, and its souls go (they come back casting what it casts now).
func _set_copies(at: int, reach: float) -> void:
	var was: bool = _copy_bits & (1 << at) != 0
	_copy_reach[at] = reach
	if was == (reach > 0.0):
		return
	_copy_bits ^= 1 << at
	_copied[at] = null
	_show_copy()
	_copy_seen = -1
	_copy_wait = 0.0
	_copy_age = 0.0
	if number >= 0 and holds(at):
		_install(at)
		if not may_cast(at):
			_end_souls(at)


## True while staff `at` casts a copied spell and not its own cards: its sigil copies, or it is a soul's
## and its holder's staff copies.
func copies(at: int) -> bool:
	if pool_holder == null:
		return _copy_bits & (1 << at) != 0
	var pool: Caster = _pool()
	return pool != null and pool.copies(pool_hand)


## The spell staff `at` has copied (its `cards` and `card_levels`), null for none yet.
func copied_spell(at: int) -> CompiledCast:
	return _copied[at] if at >= 0 and at < _copied.size() else null


## Each step of a body with a staff that copies: once someone has cast since its last look (COPY_EVERY
## after it at the soonest), or COPY_HOLD after it, every such staff looks again (one that may not change
## yet, next time); after a change none does for COPY_HOLD. A soul's takes what its holder's holds.
func _step_copies(delta: float) -> void:
	if actor.spells == null:
		return
	if pool_holder != null:
		var pool: Caster = _pool()
		if pool != null and pool.copies(pool_hand):
			for at in staff_count:
				_hold_spell(at, pool.copied_spell(pool_hand))
		return
	_copy_wait = maxf(_copy_wait - delta, 0.0)
	var told: int = actor.spells.casts_told()
	_copy_age += delta
	if _copy_wait > 0.0 or (told == _copy_seen and _copy_age < COPY_HOLD):
		return
	_copy_wait = COPY_EVERY
	_copy_age = 0.0
	var settled: bool = true
	for at in staff_count:
		if _copy_bits & (1 << at) != 0 and holds(at) and not _look_for_spell(at):
			settled = false
	_copy_seen = told if settled else -1


## Staff `at` takes the closest foe's last spell. False when it found another than it holds and may not
## change yet (`_hold_spell`).
func _look_for_spell(at: int) -> bool:
	return _hold_spell(at, _nearest_spell(at, _copy_reach[at], max_mana_of(at)))


## Staff `at` holds `spell` from now on (null: what it holds), built of its cards. One of the same cards
## changes nothing. False, and nothing changes, while a new build would cut short a cast of the staff or
## end the oldest of its shots still alive.
func _hold_spell(at: int, spell: CompiledCast) -> bool:
	var held: CompiledCast = _copied[at]
	if spell == null or spell == held or (held != null and held.cards == spell.cards and held.card_levels == spell.card_levels):
		return true
	if is_waiting(at) or actor.spells.is_staff_busy(number, at) or actor.spells.would_revoke(number, at):
		return false
	_copied[at] = spell
	shown_copy_of = _found_of
	_copy_wait = maxf(staff_of(at).copies_for, COPY_HOLD)
	_install(at)
	_signals.staff_built.emit(at)
	return true


## The last spell of the closest foe within `reach` pixels and in sight whose last one a pool of `most` mana pays (a
## dearer one the staff could never cast) and is for staff `at` to take (`_may_hold`); null with none, or where the
## closest one's is passed over (`_passed`): then nobody farther is copied either.
func _nearest_spell(at: int, reach: float, most: float) -> CompiledCast:
	_passed = false
	if actor.projectiles == null or actor.actors == null:
		return null
	var eye: Vector2 = actor.place() + actor.body_offset
	var count: int = actor.projectiles.targets_near(eye, reach, SpellsScript.HITS, actor.actors.team_of(actor.id), _near, _near_at, _near_radii)
	var found: CompiledCast = null
	var nearest: float = INF
	for i in count:
		var foe: Actor = _near[i] as Actor
		var away: float = eye.distance_squared_to(_near_at[i])
		if foe == null or away >= nearest:
			continue
		var spell: CompiledCast = actor.spells.last_cast(foe.id)
		if spell == null or spell.mana > most:
			continue
		var held: bool = _may_hold(at, spell)
		if (held or _is_withheld(spell)) and actor.projectiles.grid().sight_clear(eye, _near_at[i]):
			nearest = away
			found = spell if held else null
			_passed = not held
			_found_of = foe.id
	_near.clear()
	return found


## Whether staff `at` passes over the last spell of the closest foe it could copy from: one with cards no foe may
## copy (`SpellComponent.foes_copy`) that makes no spell for it. (A plain dash is no spell to pass over.)
func passes_over(at: int) -> bool:
	if not copies(at) or actor.spells == null:
		return false
	_nearest_spell(at, _copy_reach[at], max_mana_of(at))
	return _passed


## Whether `spell` has a card no foe may copy.
func _is_withheld(spell: CompiledCast) -> bool:
	for id: StringName in spell.cards:
		if not actor.spells.component_foes_copy(id):
			return true
	return false


## Whether staff `at` may cast `spell` as a copy: any, but for one that keeps its copies fair
## (`StaffBase.copies_at_most`), which leaves out what makes no spell for it (`CopyRules`).
func _may_hold(at: int, spell: CompiledCast) -> bool:
	return staff_of(at).copies_at_most <= 0.0 or _fair_copy(at, spell) != null


## `spell` as staff `at` casts it by `CopyRules` (null: it does not), read once a spell in a game. What its sigils would
## make of a spell stays off it: its hits are held to a share of a foe's health, and no staff of a boss has such a sigil.
func _fair_copy(at: int, spell: CompiledCast) -> CompiledStaff:
	var power: float = actor.hits_with()
	var key: String = "%s|fair%s|%s" % [_key(spell.cards, staff_of(at), spell.cards.size(), spell.card_levels, _effects.key), staff_of(at).copies_at_most, power]
	if not _cache.has(key):
		if _cache.size() >= CACHE_SIZE:
			_cache.clear()
		var made: CompiledStaff = CopyRules.fit(actor.spells, spell, staff_of(at), _spell_scale(), actor.spells.relics_of(number), power)
		if made != null:
			made.copied = true
		_cache[key] = made
	return _cache[key] as CompiledStaff


## The cards of the spell staff `at` has copied as it casts them, for its look (none: it holds none).
func copied_cards(at: int) -> Array[StringName]:
	var none: Array[StringName] = []
	var spell: CompiledCast = copied_spell(at)
	if spell == null or not copies(at):
		return none
	return _build_of(at).cards


## Staff `at` copies and is asked to cast: it casts the spell it holds, the one its holder sees. A press of
## one that holds none looks for the closest foe's first, and fizzles (`cast_fizzled`), free, with none to
## take. True when there is one to cast.
func _ready_copy(at: int, pressed: bool) -> bool:
	if at < 0 or at >= staff_count or not holds(at) or actor.spells == null or number < 0:
		return false
	if pool_holder == null and _copied[at] == null and pressed:
		_look_for_spell(at)
	if _has_build[at] != 0:
		return true
	if pressed and actor.events != null:
		actor.events.cast_fizzled.emit(number, at)
	return false


# --- A staff's pool shared by its souls (the owner, 2026-12-04) -----------------------------
# The holder's side: a summoning hand's staff is never cast by its holder, so its pool (`_mana`) and its
# cooldown (its row in Spells) are its souls' to share. The soul's side: `share_pool` and below.

## The seconds hand `at`'s staff is busy for its souls: its own cooldown in Spells, and the cast of the
## soul that cast it last (`SoulTurns.last_caster`: a wind-up's delay is set only as it leaves, after
## `pool_took`; a wind-up that waits for its body to land keeps it busy until it leaves). The last
## caster counts only while its id still names a soul of this hand (one that fell is gone, and its id
## may be another body's). INF with no Spells or caster number.
func _pool_busy(at: int) -> float:
	if actor.spells == null or number < 0:
		return INF
	var busy: float = actor.spells.cooldown_left(number, at)
	var last: int = _soul_turns.last_caster(at)
	if last >= 0 and _is_my_soul(last, at):
		var staff_at: int = _soul_turns.last_staff(at)
		busy = maxf(busy, actor.spells.cooldown_left(last, staff_at))
		if actor.spells.is_winding(last, staff_at):
			busy = maxf(busy, SOUL_WIND_BUSY)
	return busy


## True while actor id `id` is a soul in play casting this body's hand `at`'s staff.
func _is_my_soul(id: int, at: int) -> bool:
	if actor.actors == null:
		return false
	var soul: Actor = actor.actors.node_of(id) as Actor
	return soul != null and soul.caster != null and soul.caster.pool_holder == actor and soul.caster.pool_hand == at


## Its souls hold nothing that is cast from its staffs either (it was turned into a sheep, `Polymorph`).
func hush_souls() -> void:
	if _soul_bits == 0 or actor.actors == null or actor.spells == null:
		return
	for id in ActorsScript.ACTORS:
		for at in staff_count:
			if _is_my_soul(id, at):
				actor.spells.empty_hand(id)


## Each step, every summoning hand: how long its staff has stood ready for its souls (`SoulTurns`).
func _step_soul_turns(delta: float) -> void:
	for at in staff_count:
		if _soul_bits & (1 << at) == 0:
			continue
		var busy: float = _pool_busy(at)
		if busy <= 0.0:
			_soul_turns.forget_last(at)
		_soul_turns.step(at, busy <= 0.0, delta)


## The seconds before soul `soul` (its caster number) may cast hand `at`'s staff: the staff busy
## (`_pool_busy`), then the soul's turn (`SoulTurns.wait`). INF for a hand that summons no souls, and while
## its body is a sheep (`Polymorph`): the staff is a sheep's then.
func pool_wait(at: int, soul: int) -> float:
	if not holds(at) or _soul_bits & (1 << at) == 0 or actor.is_polymorphed():
		return INF
	return _pool_busy(at) + _soul_turns.wait(at, soul)


## Soul `soul` cast hand `at`'s staff from its own staff `staff`, which is busy `busy` seconds now: the
## shared staff is too, and the soul is last in turn.
func pool_took(at: int, soul: int, staff: int, busy: float) -> void:
	if actor.spells != null and number >= 0:
		actor.spells.hold_staff(number, at, busy)
	_soul_turns.took(at, soul, staff)


## Hand `at`'s staff busy no less than `seconds` (a soul's own cooldown, `_push_pool`).
func pool_hold(at: int, seconds: float) -> void:
	if actor.spells != null and number >= 0:
		actor.spells.hold_staff(number, at, seconds)


## A soul's cast of hand `at`'s staff paid `amount` from its pool.
func pool_pay(at: int, amount: float) -> void:
	if at >= 0 and at < staff_count:
		_mana[at] = maxf(_mana[at] - amount, 0.0)


## A soul's shot of hand `at`'s staff gave `amount` back (siphon), up to the staff's maximum.
func pool_refund(at: int, amount: float) -> void:
	if at >= 0 and at < staff_count:
		_mana[at] = minf(_mana[at] + amount, max_mana_of(at))


## This body is a soul casting a copy of `holder`'s staff on hand `hand` (Entities, as it places it):
## its casts are paid from that staff's pool and wait on its cooldown, in turn (`pool_holder`).
func share_pool(holder: Actor, hand: int) -> void:
	pool_holder = holder
	pool_hand = hand


## A soul's holder's Caster, while it has one; else null.
func _pool() -> Caster:
	if pool_holder == null or not is_instance_valid(pool_holder):
		return null
	return pool_holder.caster


## The seconds before this body may cast: 0 for one that is no soul, its turn on its holder's staff
## for a soul (`pool_wait`; INF once its holder is gone).
func _pool_wait() -> float:
	if pool_holder == null:
		return 0.0
	var pool: Caster = _pool()
	return pool.pool_wait(pool_hand, number) if pool != null else INF


## Staff `at`'s cast paid `amount`: from its own pool, or a soul's from its holder's staff's.
func _pay(at: int, amount: float) -> void:
	if pool_holder == null:
		_mana[at] = maxf(_mana[at] - amount, 0.0)
		return
	var pool: Caster = _pool()
	if pool != null:
		pool.pool_pay(pool_hand, amount)


## A soul's own cooldown keeps its holder's staff busy as long (its wind-up's delay, set as it leaves).
func _push_pool() -> void:
	var pool: Caster = _pool()
	if pool == null or actor.spells == null:
		return
	for at in staff_count:
		pool.pool_hold(pool_hand, actor.spells.cooldown_left(number, at))


## False for a hand whose staff summons (`SigilBase.summons`, the owner, 2026-12-04): its souls cast
## it and its holder never does; true otherwise. `cast`, `cast_ready` and `next_cast_sense` read it, so
## a seat's press does nothing and an AI never weighs it.
func may_cast(at: int) -> bool:
	return _soul_bits & (1 << at) == 0


## True when one of hand `at`'s sigils holds now: the one rule the auto cast and the HUD's glow read.
## `hurt`: the body's health below the amount's share of its most; `close`: a foe's hit shape within
## the amount's pixels of its body (`ProjectileManager.has_foe_near`, the grid brought up to date as
## any query in the tick); `kill`, `move`: less than the amount's seconds since its last kill or the end
## of its last spell's move; `still`: it has stood where it is for the amount's seconds; `full`: that
## staff's pool full; `drained`: that staff's pool below the amount's share of its most; `beat`: the
## amount's seconds since that staff last cast by itself. Read from the simulation only
## (core/sim/README.md); asked in the tick only (the auto cast, the player controller's
## `announce_stats`), never by the HUD.
func sigil_holds(at: int) -> bool:
	if at < 0 or at >= _sigil_whens.size() or not (_sigil_whens[at] is Array):
		return false
	var whens: Array = _sigil_whens[at]
	var amounts: PackedFloat32Array = _sigil_amounts[at]
	for i in whens.size():
		var amount: float = amounts[i]
		match whens[i]:
			&"hurt":
				if actor.health != null and actor.health.max_health > 0.0 and actor.health.health < amount * actor.health.max_health:
					return true
			&"close":
				if actor.projectiles != null and actor.actors != null and actor.projectiles.has_foe_near(actor.place() + actor.body_offset, amount, SpellsScript.HITS, actor.actors.team_of(actor.id), true):
					return true
			&"kill":
				if _kill_since < amount:
					return true
			&"move":
				if _move_since < amount:
					return true
			&"still":
				if _still_for >= amount:
					return true
			&"full":
				if holds(at) and _mana[at] >= _as_held(max_mana_of(at)):
					return true
			&"drained":
				if holds(at) and _mana[at] < amount * max_mana_of(at):
					return true
			&"beat":
				if _beat_since[at] >= amount:
					return true
	return false


## The sigils' clocks a step on (`_sigil_bits` not 0): the kill's and the move's, how long the body has
## stood where it is (moved since the last step: from 0 again) and each staff's beat.
func _step_sigil_clocks(delta: float) -> void:
	_kill_since = minf(_kill_since + delta, SIGIL_CLOCK_MOST)
	_move_since = minf(_move_since + delta, SIGIL_CLOCK_MOST)
	var feet: Vector2 = actor.place()
	if feet == _still_from:
		_still_for = minf(_still_for + delta, SIGIL_CLOCK_MOST)
	else:
		_still_for = 0.0
		_still_from = feet
	for at in staff_count:
		_beat_since[at] = minf(_beat_since[at] + delta, SIGIL_CLOCK_MOST)


## The sigils' clocks at their start (no staff holds a sigil): so a body without sigils keeps them as it
## was made (`at_rest`).
func _reset_sigil_clocks() -> void:
	_kill_since = SIGIL_CLOCK_MOST
	_move_since = SIGIL_CLOCK_MOST
	_still_for = 0.0
	_still_from = Vector2.INF
	_beat_since.fill(0.0)


## A foe died (combat's `enemy_died`): the body's own kill starts its `kill` clock, while a staff of it
## holds a sigil.
func _on_kill(killer: int, _enemy: Node, _position: Vector2, _shot: int) -> void:
	if _sigil_bits != 0 and killer == number and number >= 0:
		_kill_since = 0.0


## A move a spell asked of a body ended (`caster_move_finished`): the body's own starts its `move`
## clock, while a staff of it holds a sigil.
func _on_move_finished(caster: int, _mode: StringName, _position: Vector2, _tag: int, _walled: bool) -> void:
	if _sigil_bits != 0 and caster == number and number >= 0:
		_move_since = 0.0


# --- Left behind (kept staffs, KS12) -----------------------------------------------------

## A move a spell asks of a body begins (`caster_move_requested`; the body may have moved already, a
## teleport has): where the body's own first one since its last step began, which is where that step put
## its hand, its staff's tip and its aim (`_push_place`), is kept, while a staff of it holds a sigil, for
## the staffs that stay there (`_step_left_behind`). Only what the body does itself
## (`SigilBase.LEAVING_MOVES`): a pull, a swap or a recoil leaves nothing.
func _on_move_requested(caster: int, mode: StringName, _move: Vector2, _seconds: float, _tag: int) -> void:
	if _sigil_bits == 0 or caster != number or number < 0 or _left_hand.is_finite() or not _placed_feet.is_finite() or not SigilBase.LEAVING_MOVES.has(mode):
		return
	_left_hand = _placed_pivot
	_left_tip = _placed_tip
	_left_aim = _placed_aim


## Its own move began since its last step: every staff on a hand with a sigil that leaves it behind casts its next
## spell once from there (`Spells.cast_from_spot`), along the aim the body had then. One that is busy,
## holds something, lacks the mana or would move the body casts nothing, and nothing is saved up.
func _step_left_behind() -> void:
	var hand: Vector2 = _left_hand
	_left_hand = Vector2.INF
	# (A burrow has its body going under by now: what stays behind casts all the same.)
	if actor.spells == null or rests() or _pool_wait() > 0.0:
		return
	for at in staff_count:
		if _sigil_bits & (1 << at) == 0 or not _sigil_whens[at].has(SigilBase.LEAVES) or not may_cast(at):
			continue
		if copies(at) and not _ready_copy(at, false):
			continue
		if not has_staff(at):
			continue
		var spent: float = actor.spells.cast_from_spot(number, at, hand, _left_tip, _left_aim, free_mana(at))
		if spent == SpellsScript.REFUSED:
			continue
		_pay(at, spent)
		# A cast by itself: its staff's beat counts from here.
		_beat_since[at] = 0.0
		if actor.events != null:
			actor.events.actor_cast.emit(actor.id, actor)


## Each step: every staff on a hand with a sigil that holds, which its driver neither presses nor
## holds, is cast as a held button's repeat (no new press, so no `on recast`), along the body's aim, at
## its own cooldown and mana: only when Spells says it is ready (`cast_ready`), never while its
## sustained cards are on (that cast would switch them off). Its wind-up is a cast's as any (an
## enemy's telegraph).
func _auto_cast(intent: ActorIntent) -> void:
	for at in staff_count:
		if _has_build[at] == 0 or _sigil_bits & (1 << at) == 0:
			continue
		if intent.is_pressed(at) or intent.is_held(at) or actor.spells.is_holding(number, at):
			continue
		if not actor.spells.cast_ready(number, at, 0.0, free_mana(at)) or not sigil_holds(at):
			continue
		# The body's own cast, no driver's: its wind-up goes on when the driver changes (`own`); its
		# beat counts from when it is made (`cast`), on a landing too.
		cast(at, false, true)


## As its scene and data made it (props W2, `ActorComponent.at_rest`): its start cards unchanged
## and every pool full, and no staff holds a sigil (its clocks run). The staff on show is in the
## actor's `rest_leaf`.
func at_rest() -> bool:
	if _edited or _own_winds != 0 or _wait_count != 0 or _sigil_bits != 0 or pool_holder != null:
		return false
	for at in staff_count:
		if _mana[at] != _as_held(max_mana_of(at)):
			return false
	return true


## `value` as a pool holds it (a float32: `_mana`), so a pool filled to a most it cannot hold
## exactly still counts as full.
static func _as_held(value: float) -> float:
	_held_scratch[0] = value
	return _held_scratch[0]


## The projectile manager's anchor at the body and Spells' aim from the staff tip.
## The step sends them only when the body moved, turned or showed another staff since the last
## time (every actor does this every step; performance pass, 2026-10-28).
func _push_place() -> void:
	# `actor.aim_pivot()` and `actor.muzzle_position()` written out, each read once: a moving body
	# sends its place every step (the bodies' step, performance pass 2026-11-28); the same sums.
	var feet: Vector2 = actor.place()
	var anchor: Vector2 = feet + actor.body_offset
	var aim: Vector2 = actor.aim
	var pivot: Vector2 = feet + actor.hand_offset
	var reach: float = tip()
	var tip_at: Vector2 = pivot + aim * (reach if reach > 0.0 else actor.staff_reach)
	var projectiles: ProjectilesScript = actor.projectiles
	if projectiles != null:
		# The anchor and the staff tip clipped to walls (`_origin`), in one call.
		tip_at = projectiles.place_caster(number, anchor, feet, tip_at)
	var spells: SpellsScript = actor.spells
	if spells != null:
		spells.set_aim(number, tip_at, aim, pivot)
	_placed_feet = feet
	_placed_aim = aim
	_placed_current = current
	_placed_anchor = anchor
	_placed_tip = tip_at
	_placed_pivot = pivot


## Send what `_push_place` sent last again, before a cast: a new run may have cleared the systems
## since, while the body stood still.
func _push_place_again() -> void:
	if not _placed_feet.is_finite():
		return
	if actor.projectiles != null:
		actor.projectiles.set_anchor(number, _placed_anchor)
	if actor.spells != null:
		actor.spells.set_aim(number, _placed_tip, _placed_aim, _placed_pivot)


## Where a cast leaves: the staff tip, or where a wall cuts the staff (the manager takes no pool
## slot for a shot that starts inside a wall).
func _origin() -> Vector2:
	var tip: Vector2 = actor.muzzle_position()
	if actor.projectiles != null:
		# A Void Step wearer's staff is not cut by the void it stands over (`RoomGrid.shot_hit`).
		var from: Vector2 = actor.place()
		var t: float = actor.projectiles.grid().shot_hit(from, tip, actor.projectiles.crosses_void(actor.id))
		return tip if t < 0.0 else from.lerp(tip, t)
	return tip


## Cast staff `at` now. Returns true if it cast (or switched its sustained cards off). Does
## nothing while the actor is down or for a staff with no build. `pressed`: a new press, not a held
## button's repeat, which also sets off the staff's live `on recast` carriers, busy or not
## (`Spells.press_staff`). `own`: the body's own cast, no driver's (a prop's trigger, props W6): its
## wind-up goes on when the driver changes (`cancel_winds`).
##
## While a jump has the body in the air it casts nothing: the cast is kept and made once it has landed
## (`_wait`, `_cast_waiting`; the class doc), and this returns false.
func cast(at: int, pressed: bool = true, own: bool = false) -> bool:
	if actor.is_down() or actor.holds_casts() or not may_cast(at) or _pool_wait() > 0.0:
		return false
	if copies(at) and not _ready_copy(at, pressed):
		return false
	if not has_staff(at):
		return false
	if actor.is_airborne():
		if pressed:
			# The press is the detonation, busy or not (`Spells.press_staff`): now, and only now.
			actor.spells.recast_staff(number, at)
		_wait(at, pressed, own)
		return false
	if own:
		_own_winds |= 1 << at
	else:
		_own_winds &= ~(1 << at)
	_push_place_again()
	var stands: bool = actor.spells.is_standing(number, at)
	var origin: Vector2 = actor.spells.cast_origin_of(number, at) if stands else _origin()
	var direction: Vector2 = actor.spells.cast_way_of(number, at) if stands else actor.aim
	# The way the body walks, for a dash it casts (staffs A6a).
	var mana: float = free_mana(at)
	var walk: Vector2 = actor.intent.move
	var spent: float = actor.spells.press_staff(number, at, origin, direction, mana, walk) if pressed else actor.spells.cast_staff(number, at, origin, direction, mana, walk)
	if spent == SpellsScript.REFUSED:
		return false
	_pay(at, spent)
	if pool_holder != null:
		var pool: Caster = _pool()
		if pool != null:
			pool.pool_took(pool_hand, number, at, actor.spells.cooldown_left(number, at))
	if own and _sigil_bits & (1 << at) != 0:
		# A cast by itself, made now or on the landing it waited for: its staff's beat counts from here.
		_beat_since[at] = 0.0
	_signals.cast_done.emit(at, origin, direction)
	if actor.events != null:
		actor.events.actor_cast.emit(actor.id, actor)
	return true


## Keeps a cast of staff `at` asked in the air for the landing: once a staff, where it was first
## asked. `pressed` (a new press) and `own` stay on it: a held repeat pressed anew becomes a press.
func _wait(at: int, pressed: bool, own: bool) -> void:
	var flags: int = (WAIT_PRESSED if pressed else 0) | (WAIT_OWN if own else 0)
	for i in _wait_count:
		if _waits[i] & WAIT_STAFF == at:
			_waits[i] |= flags
			return
	_waits[_wait_count] = at | flags
	_wait_count += 1


## A held button's repeat that waits (no new press, not the body's own) waits no more once its
## button is let go: a hold let go before the landing asks for nothing (the owner, 2026-12-01). A
## button still down as the body lands casts, as a held button does.
func _drop_let_go(intent: ActorIntent) -> void:
	var i: int = 0
	while i < _wait_count:
		var asked: int = _waits[i]
		if asked & (WAIT_PRESSED | WAIT_OWN) == 0 and not intent.is_held(asked & WAIT_STAFF):
			_drop_wait(i)
		else:
			i += 1


## The body is on the floor: the casts that waited for it are made, in the order asked, each once its
## staff is free (no delay left, no cast winding up: until then it waits on, and the ones behind it
## go first). One that takes the body off the floor again (a Leap) leaves the rest waiting for that
## landing. A cast made casts, winds up, switches a hold off or fizzles as any; its press's
## `on recast` went off when it was pressed (`cast`), so it sets none off again.
func _cast_waiting() -> void:
	var i: int = 0
	while i < _wait_count and not actor.is_airborne():
		var asked: int = _waits[i]
		var at: int = asked & WAIT_STAFF
		if has_staff(at) and (actor.spells.cooldown_left(number, at) > 0.0 or actor.spells.is_winding(number, at)):
			i += 1
			continue
		_drop_wait(i)
		if has_staff(at):
			_show(at)
			cast(at, false, asked & WAIT_OWN != 0)


## Takes the waiting cast at `i` off the list, the ones behind it kept in order.
func _drop_wait(i: int) -> void:
	for n in range(i, _wait_count - 1):
		_waits[n] = _waits[n + 1]
	_wait_count -= 1
	_waits[_wait_count] = 0


## The cast of staff `at` that waits for a landing waits no more (its hand emptied, its staff built
## again, its wind-up cancelled).
func _forget_wait(at: int) -> void:
	for i in _wait_count:
		if _waits[i] & WAIT_STAFF == at:
			_drop_wait(i)
			return


## No cast waits for a landing any more, nor one from where a move began (the body was placed anew: `Actor.placed`).
func forget_waits() -> void:
	_left_hand = Vector2.INF
	_wait_count = 0
	_waits.fill(0)


## True while a cast of staff `at` waits for the body to land.
func is_waiting(at: int) -> bool:
	for i in _wait_count:
		if _waits[i] & WAIT_STAFF == at:
			return true
	return false


## The mana staff `at` holds now (0 for a staff that does not exist).
func mana_of(at: int) -> float:
	if pool_holder != null:
		# A soul's: its holder's staff's pool.
		var pool: Caster = _pool()
		return pool.mana_of(pool_hand) if pool != null else 0.0
	return _mana[at] if at >= 0 and at < _mana.size() else 0.0


## The most mana staff `at` holds: its staff's pool (0 for an empty hand).
func max_mana_of(at: int) -> float:
	return staff_of(at).max_mana if holds(at) else 0.0


## Set the mana staff `at` holds, kept within 0 and its maximum (a rejoin's kept mana,
## `Inventory.set_staff_mana`; tests).
func set_mana(at: int, value: float) -> void:
	if at >= 0 and at < _mana.size():
		_mana[at] = clampf(value, 0.0, max_mana_of(at))


## Mana a cast of staff `at` may use now: its pool, minus what its sustained cards hold.
func free_mana(at: int) -> float:
	var reserved: float = actor.spells.reserved_mana(number, at) if actor.spells != null and number >= 0 else 0.0
	return maxf(mana_of(at) - reserved, 0.0)


## True when button `at` exists and holds a staff (not an empty hand), whatever its cards.
func holds(at: int) -> bool:
	return at >= 0 and at < staff_count and empty_hands & (1 << at) == 0


## The first button that holds a staff, or 0 when every hand is empty.
func first_held() -> int:
	for at in staff_count:
		if holds(at):
			return at
	return 0


## True when staff `at` has a build that can cast.
func has_staff(at: int) -> bool:
	return actor.spells != null and number >= 0 and at >= 0 and at < staff_count and _has_build[at] != 0


## True while staff `at` winds up a cast (pressed, not yet left; docs/milestones/cast-timing.md).
func is_winding(at: int) -> bool:
	return has_staff(at) and actor.spells.is_winding(number, at)


## Seconds the cast staff `at` winds up has left before it leaves (stretched by a chill, held by a
## freeze: `hold_winds`), 0 when none winds up: what an AI's aim lock is measured against (boss plan
## OB14).
func wind_left(at: int) -> float:
	return actor.spells.cooldown_left(number, at) if is_winding(at) else 0.0


## True while a cast of its own is under way: a staff winds one up, or one works from its hand (a beam, a
## swing: `Carrier.in_hand`). What is loose (a shot, an orbit, sustained or not) is no longer one.
func is_casting() -> bool:
	if actor.spells == null or number < 0:
		return false
	for at in staff_count:
		if is_winding(at):
			return true
	return actor.spells.in_hand(number)


## Every cast its driver wound up leaves no more, for free (its driver changed: `Actor.drive`); the
## body's own (`cast`'s `own`: a lit barrel's fuse) go on.
func cancel_winds() -> void:
	# The casts its driver asked in the air, waiting for the landing, go the same way.
	var i: int = 0
	while i < _wait_count:
		if _waits[i] & WAIT_OWN == 0:
			_drop_wait(i)
		else:
			i += 1
	if actor.spells == null or number < 0:
		return
	if _own_winds == 0:
		actor.spells.cancel_winds(number)
		return
	for at in staff_count:
		if _own_winds & (1 << at) == 0:
			actor.spells.cancel_wind(number, at)


## It casts nothing for `seconds` (`Actor.holds_casts`), and what it winds up leaves no more, for free, from
## its next step on: never inside the hit that asks it.
func rest(seconds: float) -> void:
	_rest_left = maxf(_rest_left, seconds)


## True while it rests.
func rests() -> bool:
	return _rest_left > 0.0


func _step_rest(delta: float) -> void:
	if is_casting():
		cancel_winds()
	_rest_left = maxf(_rest_left - delta, 0.0)


## The cast staff `at` winds up leaves no more, for free (a prop left the state that cast it).
func cancel_wind(at: int) -> void:
	_forget_wait(at)
	if actor.spells != null and number >= 0:
		actor.spells.cancel_wind(number, at)


## True while staff `at` holds a sustained card on.
func is_holding(at: int) -> bool:
	return has_staff(at) and actor.spells.is_holding(number, at)


## The card ids of staff `at` as a copy, one per slot (`&""` for an empty slot).
func cards_of(at: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if holds(at):
		out.assign(_cards[at])
	return out


## The levels of staff `at`'s cards by slot as a copy (run loop RL6a; 1 for an empty slot; empty for an
## empty hand).
func levels_of(at: int) -> PackedInt32Array:
	return (_levels[at] as PackedInt32Array).duplicate() if holds(at) else PackedInt32Array()


## How many slots staff `at` has (0 for an empty hand).
func slot_count(at: int = 0) -> int:
	return staff_of(at).slots + (extra_slots if at == 0 else 0) if holds(at) else 0


## The staff of button `at`: its own in `staffs`, else `staff`, else a plain one of 4 slots.
func staff_of(at: int) -> StaffBase:
	if at >= 0 and at < staffs.size() and staffs[at] != null:
		return staffs[at]
	return _staff_or_plain()


## Pixels from the hand to the tip of the staff on show (0: the actor's own reach).
func tip() -> float:
	return staff_of(current).tip


## Pixels the staff on show runs on behind the hand (`StaffBase.butt`).
func butt() -> float:
	return staff_of(current).butt


## Put staff `at` on show (`current`); another than the one shown sends `staff_shown` (the poof), as
## does the same button holding a new staff (`anew`: `fill_hand` with every hand empty before).
func _show(at: int, anew: bool = false) -> void:
	if at == current and not anew:
		return
	current = at
	if actor.events != null:
		actor.events.staff_shown.emit(actor.id, actor, at)


## The plain view of staff `at` for a builder (`Spells.staff_view`); empty without Spells and for
## an empty hand. A staff that copies is seen as the spell it holds (`copied` true; no card yet: none).
func plan_of(at: int) -> Dictionary:
	if actor.spells == null or not holds(at):
		return {}
	var view: Dictionary
	if copies(at):
		var spell: CompiledCast = copied_spell(at)
		var cards: Array[StringName] = spell.cards if spell != null else ([] as Array[StringName])
		view = actor.spells.staff_view(cards, staff_of(at), spell.card_levels if spell != null else PackedInt32Array(), actor.spells.relics_of(number), cards.size(), _shaping_of(at))
		view["copied"] = true
	else:
		view = actor.spells.staff_view(cards_of(at), staff_of(at), levels_of(at), actor.spells.relics_of(number), -1, _shaping_of(at))
	# Its sigils (staff-language L4), for the corner panel: ids in the order put on.
	view["sigils"] = sigils_of(at)
	return view


## The carrier card of the carrier staff `at` cast last (`Spells.last_carrier_card`), or &"".
func last_carrier_card(at: int) -> StringName:
	return actor.spells.last_carrier_card(number, at) if has_staff(at) else &""


## Hold the staffs of `entries` (an enemy's or a prop's data: `StaffCards`, at most 4) from the start,
## one per button, their cards built when the actor enters play. Before the actor is ready.
func hold_staffs(entries: Array[StaffCards], extra_card: StringName = &"") -> void:
	var held: Array[StaffBase] = []
	var cards: Array = []
	var sigils: Array = []
	var levels: Array = []
	for entry: StaffCards in entries.slice(0, MAX_STAFFS):
		held.append(entry.staff if entry != null else null)
		cards.append(entry.cards.duplicate() if entry != null else [])
		sigils.append(entry.sigils.duplicate() if entry != null else [])
		levels.append(entry.levels.duplicate() if entry != null else PackedInt32Array())
	if held.is_empty():
		return
	start_sigils = sigils
	extra_slots = 0
	if extra_card != &"" and held[0] != null:
		# An elite's card (connected biomes CB11): one slot more on its first staff, the card in front of
		# its own (a modifier reads the cards after it).
		var first: Array = [extra_card]
		first.append_array((cards[0] as Array).slice(0, held[0].slots))
		cards[0] = first
		if not (levels[0] as PackedInt32Array).is_empty():
			levels[0] = PackedInt32Array([CardLevels.FIRST]) + (levels[0] as PackedInt32Array)
		extra_slots = 1
	staff_count = held.size()
	staffs = held
	staff = held[0]
	start_cards = cards
	start_levels = levels


## Build `cards` (card ids by slot) at `levels` (their levels by slot, run loop RL6a; empty: all at the
## first) into staff `at`: cut or padded to the staff's slots, compiled (once per staff, cards and
## levels, for every caster) and installed in Spells; `staff_built` follows.
## Nothing is refused for what the cards do; an empty staff casts nothing. Returns false only for
## a staff that does not exist (no such button, or an empty hand).
func set_staff(at: int, cards: Array[StringName], levels: PackedInt32Array = PackedInt32Array()) -> bool:
	if not holds(at):
		return false
	var row: Array[StringName] = []
	var row_levels := PackedInt32Array()
	for slot in slot_count(at):
		row.append(cards[slot] if slot < cards.size() else &"")
		row_levels.append(CardLevels.level_at(levels, slot) if row[slot] != &"" else CardLevels.FIRST)
	_cards[at] = row
	_levels[at] = row_levels
	_edited = true
	_install(at)
	if not may_cast(at):
		# Its souls cast the cards they were made with: they go, and come back with these.
		_end_souls(at)
	_signals.staff_built.emit(at)
	return true


## Put `base` on the empty hand `at` (items I6: a staff picked up), holding `cards` (card ids by
## slot) and `mana` (kept within its pool: a staff off a hand regains none, so it comes back as it
## left), built and installed as `set_staff` does; it waits its own cooldown before it casts (drawn:
## a staff moved between hands skips no delay, items I7); with every hand empty before, it goes on
## show (`staff_shown` even on the button shown before: another staff is on it).
## Returns false, and nothing changes, for a button it has not, a hand that holds a staff, or no
## staff.
func fill_hand(at: int, base: StaffBase, cards: Array[StringName], mana: float, levels: PackedInt32Array = PackedInt32Array()) -> bool:
	if base == null or at < 0 or at >= staff_count or holds(at):
		return false
	var none_held: bool = not holds(current)
	if staffs.size() < MAX_STAFFS:
		staffs.resize(MAX_STAFFS)
	staffs[at] = base
	empty_hands &= ~(1 << at)
	_mana[at] = clampf(mana, 0.0, base.max_mana)
	set_staff(at, cards, levels)
	# Drawn: it waits its own cooldown before it casts (items I7), whatever the hand waited for.
	if actor.spells != null and number >= 0:
		actor.spells.hold_staff(number, at, base.cooldown)
	if none_held:
		_show(at, true)
	return true


## Hand `at` holds the same staff with other numbers, `base` (kept staffs KS6: grown while held): its wind-up ends, its pool
## is `mana`, and it waits its cooldown as one just picked up. What is on show stays. False for a hand that holds none.
func renew_staff(at: int, base: StaffBase, cards: Array[StringName], mana: float, levels: PackedInt32Array = PackedInt32Array()) -> bool:
	if base == null or not holds(at):
		return false
	cancel_wind(at)
	if staffs.size() < MAX_STAFFS:
		staffs.resize(MAX_STAFFS)
	staffs[at] = base
	_mana[at] = clampf(mana, 0.0, base.max_mana)
	set_staff(at, cards, levels)
	if actor.spells != null and number >= 0:
		actor.spells.hold_staff(number, at, base.cooldown)
	return true


## Empty hand `at` (items I7: a staff put in the bag or dropped): it holds no staff, no cards and no
## mana from now on, its wind-up and sustained cards end, and the staff on show moves to the first
## hand still held (with none, `current` stays where it was and nothing is put on show: the look
## shows the plain staff);
## `staff_built` follows. Returns the mana it held (what the staff keeps off a hand), or -1, and
## nothing changes, for a hand that holds no staff.
func empty_hand(at: int) -> float:
	if not holds(at):
		return -1.0
	var kept: float = _mana[at]
	cancel_wind(at)
	empty_hands |= 1 << at
	if at < staffs.size():
		staffs[at] = null
	_cards[at] = [] as Array[StringName]
	_levels[at] = PackedInt32Array()
	_mana[at] = 0.0
	set_sigils(at, [] as Array[SigilBase])
	_edited = true
	_install(at)
	if current == at and holds(first_held()):
		_show(first_held())
	_signals.staff_built.emit(at)
	return kept


## Staff `at` may cast at once: no cooldown left.
func make_ready(at: int) -> void:
	if actor.spells != null and number >= 0:
		actor.spells.ready_staff(number, at)


## Hold `new_staffs` (1-4, one per button; a null one falls back to `staff`, as in `hold_staffs`)
## with `new_cards` (card ids by slot, per staff) instead of the staffs it held: a boss's phase
## (`Phases`). Every button it is given holds its staff (none is an empty hand). Each pool starts
## full and each staff ready, with no cooldown left (boss plan OB14: so a phase's Big Sweep is its
## first move); a button it no longer has is emptied (its sustained cards end). `staff_built`
## follows for each.
func replace_staffs(new_staffs: Array[StaffBase], new_cards: Array, new_levels: Array = []) -> void:
	if new_staffs.is_empty():
		return
	var before: int = staff_count
	_edited = true
	# The old staffs' sigils go with them (a phase's own are put on by its Inventory, `replace_hands`).
	for at in MAX_STAFFS:
		set_sigils(at, [] as Array[SigilBase])
	staffs = new_staffs.duplicate()
	staff = staffs[0]
	staff_count = clampi(staffs.size(), 1, MAX_STAFFS)
	# An elite's slot more was its own first staff's (connected biomes CB11): new staffs have none.
	extra_slots = 0
	empty_hands = 0
	for at in MAX_STAFFS:
		_mana[at] = max_mana_of(at)
	for at in maxi(before, staff_count):
		var cards: Array[StringName] = []
		if at < new_cards.size() and new_cards[at] is Array:
			for id: Variant in new_cards[at]:
				cards.append(StringName(str(id)))
		if at < staff_count:
			set_staff(at, cards, new_levels[at] if at < new_levels.size() else PackedInt32Array())
			make_ready(at)
		else:
			_cards[at] = [] as Array[StringName]
			_levels[at] = PackedInt32Array()
			_install(at)
			_signals.staff_built.emit(at)


## The next cast's mana (`Spells.next_cast_mana`): the cast a press would fire with the staff's
## free mana (one it cannot pay is skipped); REFUSED (-1) with no build.
func next_cast_mana(at: int = 0) -> float:
	return actor.spells.next_cast_mana(number, at, free_mana(at)) if has_staff(at) else SpellsScript.REFUSED


## How far the next cast reaches along the aim (0 for one that is not aimed, or no build).
func next_cast_reach(at: int = 0) -> float:
	return actor.spells.next_cast_reach(number, at, free_mana(at)) if has_staff(at) else 0.0


## What the next cast of staff `at` does (`Spells.next_cast_sense`, a `CastSense`), or null with
## no build: what an AI reads to play whatever staffs the actor holds (docs/milestones/M2-enemy-ai.md).
func next_cast_sense(at: int = 0) -> CastSense:
	return actor.spells.next_cast_sense(number, at, free_mana(at)) if has_staff(at) and may_cast(at) else null


## What staff `at` casts after its next cast (`Spells.sense_after_next`), or null: none, a cycle of
## one, or a staff that may not cast. An enemy's AI asks it before it passes a cast over (`skip_cast`).
func sense_after_next(at: int = 0) -> CastSense:
	return actor.spells.sense_after_next(number, at, free_mana(at)) if has_staff(at) and may_cast(at) else null


## Passes over staff `at`'s next cast as if cast, nothing leaving or paid (`Spells.skip_cast`): its
## delay runs, and the staff's cooldown when it ends the cycle. Only an enemy's AI calls it
## (gameplay/ai/README.md, "Skipping"); no player input does. False when it may not (down, no staff,
## busy, its pool's turn not come).
func skip_cast(at: int) -> bool:
	if actor.is_down() or not has_staff(at) or not may_cast(at) or _pool_wait() > 0.0:
		return false
	if not actor.spells.skip_cast(number, at, free_mana(at)):
		return false
	if pool_holder != null:
		var pool: Caster = _pool()
		if pool != null:
			pool.pool_took(pool_hand, number, at, actor.spells.cooldown_left(number, at))
	return true


## What the staff `base` holding `cards` (ids by slot) would cast first, as a `CastSense` (a staff
## starts its cycle anew when it is built, so its next cast once built): an AI weighing a staff it
## might take or a card it might put in (items I9). Null for a build that casts nothing, no Spells,
## or, with `slot` >= 0, a card in that slot that does nothing (no cast of the cycle reads it, or
## every cast that does wastes it: `CompiledStaff.wasted`). Compiled once per staff and cards, shared
## by every caster: a build held is the staffs' own cache's, any other is kept apart (`_trials`), so
## trying never starts the staffs' cache over.
func sense_of_build(base: StaffBase, cards: Array[StringName], slot: int = -1) -> CastSense:
	if base == null or actor.spells == null:
		return null
	var compiled: CompiledStaff = _tried(cards, base)
	if compiled.is_empty():
		return null
	if slot >= 0 and (compiled.wasted.has(slot) or not _reads(compiled, slot)):
		return null
	var sense: CastSense = compiled.casts[0].sense
	return sense if sense != null and not sense.empty else null


## The hit radius of the next cast's first carrier (0 for none).
func next_cast_radius(at: int = 0) -> float:
	return actor.spells.next_cast_radius(number, at, free_mana(at)) if has_staff(at) else 0.0


## True when a cast of staff `at` can leave within `within` seconds (one it cannot pay is skipped,
## docs/milestones/cast-timing.md): its delay is no
## longer than that and the mana is there.
func cast_ready(within: float, at: int = 0) -> bool:
	# An AI asks every step while its target is in reach: one call to Spells.
	return has_staff(at) and may_cast(at) and not actor.holds_casts() and _pool_wait() <= within and actor.spells.cast_ready(number, at, within, mana_of(at))


## Name the actor's hurt circle as its caster number's (its actor id), so its own spells pass
## it unless they self-hit, as a wizard's always did; every other actor's spells hit it. The
## Hurtbox calls it too.
func own_hurtbox() -> void:
	if number >= 0 and actor.projectiles != null:
		actor.projectiles.set_target_owner(actor, actor.belongs_to if actor.belongs_to >= 0 else number)


## Its holder holds `relics` now (each copy, in the bag's order; run loop RL7a): what they do is worked
## out (`RelicEffects.of`) and taken as its Inventory's would be (`set_relic_effects`). For a body with no
## Inventory (a test, a tool). Returns whether what shapes its spells changed.
func set_relics(relics: Array[RelicBase]) -> bool:
	return set_relic_effects(RelicEffects.of(relics))


## What its holder's relics do now (RL7c, handed by its own body's Inventory on every change of the relics
## bag, the summary the bag's `relics_changed` carries): Spells is told its part, and when what shapes its spells
## changed every staff it holds is built again with it (`rebuild`: `staff_built` for each), so a relic
## taken changes its spells at once. Returns whether it changed.
func set_relic_effects(effects: RelicEffects) -> bool:
	_effects = effects if effects != null else RelicEffects.new()
	if not _sense_relics(false):
		return false
	rebuild()
	return true


## After a snapshot (core/sim/README.md, "Snapshots"): Spells is told its relics again, from its
## Inventory's bag (the state), as it was before; its compiled staffs are Spells' own state.
func rebuild_derived() -> void:
	_due_builds.clear()
	_sense_relics(true)
	_show_copy()


## `shown_copy`, read again of the staffs it holds.
func _show_copy() -> void:
	shown_copy = []
	for at in staff_count:
		if copies(at) and copied_spell(at) != null:
			shown_copy = copied_cards(at)


## Tells Spells the relics that shape its spells (`Spells.sense_relics`, `RelicEffects.shaping`): worked out
## from its Inventory's bag first (`from_bag`, when it has one), else what it was told last. True when
## that changed what its staffs compile with.
func _sense_relics(from_bag: bool) -> bool:
	if from_bag and actor.inventory != null:
		_effects = actor.inventory.relic_effects()
	if actor.spells == null or number < 0:
		return false
	return actor.spells.sense_relics(number, _effects.shaping)


## Compile (or find) and install staff `at`, with the cards it is lent; `keep_turn`: its cycle goes on
## where it was.
func _install(at: int, keep_turn: bool = false) -> void:
	# A staff built again starts anew: a cast of the old one that waited for a landing is not made.
	_forget_wait(at)
	_due_builds.erase(at)
	if actor.spells == null or number < 0:
		_has_build[at] = 0
		return
	_has_build[at] = 1 if actor.spells.install_staff(number, at, _build_of(at), keep_turn) != 0 else 0
	if copies(at):
		shown_copy = copied_cards(at)


## Staff `at` compiled (or found), with the cards it is lent; one that copies, of the spell it holds alone.
func _build_of(at: int) -> CompiledStaff:
	if copies(at):
		var spell: CompiledCast = _copied[at]
		if spell != null and staff_of(at).copies_at_most > 0.0:
			var fair: CompiledStaff = _fair_copy(at, spell)
			if fair != null:
				return fair
			spell = null
		var of: Array[StringName] = spell.cards if spell != null else ([] as Array[StringName])
		return _compiled(of, staff_of(at), of.size(), spell.card_levels if spell != null else PackedInt32Array(), true, _shaping_of(at))
	var cards: Array[StringName] = _cards[at]
	var levels: PackedInt32Array = _levels[at]
	if not lent.is_empty():
		var with: Array = with_lent(cards, levels, lent)
		cards = with[0]
		levels = with[1]
	return _compiled(cards, staff_of(at), slot_count(at), levels, false, _shaping_of(at))


func _compiled(cards: Array[StringName], base: StaffBase, slots: int, levels: PackedInt32Array = PackedInt32Array(), copied: bool = false, shaping: StaffShaping = null) -> CompiledStaff:
	var relics: Array[RelicBase] = actor.spells.relics_of(number)
	var key: String = _key(cards, base, slots, levels, _effects.key) + ("|copied" if copied else "") + ("|shaped:" + shaping.key if shaping != null else "")
	var found: CompiledStaff = _cache.get(key) as CompiledStaff
	if found != null:
		return found
	if _cache.size() >= CACHE_SIZE:
		_cache.clear()
	found = actor.spells.compile_staff(cards, base, _spell_scale(), slots, levels, relics, _is_foe(), shaping)
	found.copied = copied
	_cache[key] = found
	return found


## The compiled staff of `cards` on `base` for a trial: the staffs' own cache's when it is there (a
## build held), else the trials' (made there, never in the staffs' own).
func _tried(cards: Array[StringName], base: StaffBase) -> CompiledStaff:
	# The first staff of an elite reads its slot more (connected biomes CB11).
	var slots: int = base.slots + (extra_slots if base == staff_of(0) else 0)
	var relics: Array[RelicBase] = actor.spells.relics_of(number)
	var key: String = _key(cards, base, slots, PackedInt32Array(), _effects.key)
	var found: CompiledStaff = _cache.get(key) as CompiledStaff
	if found == null:
		found = _trials.get(key) as CompiledStaff
	if found != null:
		return found
	if _trials.size() >= CACHE_SIZE:
		_trials.clear()
	found = actor.spells.compile_staff(cards, base, _spell_scale(), slots, PackedInt32Array(), relics, _is_foe())
	_trials[key] = found
	return found


## The caches' key of `cards` at `levels` on `base` with `slots` slots (-1: the staff's own) at the
## body's spell scale: "spells id|staff id|slots|scale|cards", "|foe" after the scale for a foe's, and "|levels" when a card is above the
## first level (run loop RL6a: a level 2 bolt never reads as a level 1), and "|relics:..." with the key of
## the relics that shape its spells (RL7a: a bolt with Splitting Seed never reads as one without;
## `RelicEffects.key`, RL7c).
func _key(cards: Array[StringName], base: StaffBase, slots: int = -1, levels: PackedInt32Array = PackedInt32Array(), relic_key: String = "") -> String:
	var key: String = "%d|%d|%d|%s%s|%s" % [actor.spells.get_instance_id(), base.get_instance_id(), slots if slots >= 0 else base.slots, _spell_scale(), "|foe" if _is_foe() else "", ",".join(PackedStringArray(cards))]
	if CardLevels.any_above(levels):
		key += "|" + ",".join(PackedStringArray(Array(levels)))
	if relic_key != "":
		key += "|relics:" + relic_key
	return key


## The size its spells are built at (boss plan OB7): its body's `Stats.spell_scale`, 1 without.
func _spell_scale() -> float:
	return actor.stats.spell_scale if actor.stats != null else 1.0


## Whether its staffs are compiled as a foe's (`StaffCompiler.compile`): its body's own side, whoever drives it now.
func _is_foe() -> bool:
	return actor.own_team() != ActorsScript.TEAM_WIZARDS


## Build every staff it holds again with the cards it holds (its body's spell scale changed: a
## boss's phase with stats of its own, `Phases`); `staff_built` follows for each. A staff built
## again starts its cycle anew, as after an edit.
func rebuild() -> void:
	if number < 0:
		return
	for at in staff_count:
		if holds(at):
			_install(at)
			_signals.staff_built.emit(at)


## True when a cast of `compiled`'s cycle reads the card in `slot`.
static func _reads(compiled: CompiledStaff, slot: int) -> bool:
	for cast: CompiledCast in compiled.casts:
		if cast.slots.has(slot):
			return true
	return false


## The staff the cards sit in: `staff`, or a plain one of 4 slots when none is set.
func _staff_or_plain() -> StaffBase:
	if staff != null:
		return staff
	if _plain == null:
		_plain = StaffBase.new()
		_plain.slots = SpellLimits.STAFFS
		_plain.wind_up = 0.0
		_plain.cooldown = 0.0
	return _plain


## Take the caster number from the actor (`Actor.open_caster_number`); -1 when it has none.
func _open_number() -> void:
	if number < 0:
		number = actor.open_caster_number()


func _close_number() -> void:
	if number < 0:
		return
	if actor.projectiles != null and is_instance_valid(actor.projectiles):
		actor.projectiles.clear_anchor(number)
	if actor.spells != null and is_instance_valid(actor.spells):
		actor.spells.clear_aim(number)
	_placed_feet = Vector2.INF
	actor.close_caster_number()
	number = -1
	forget_waits()
	_has_build.fill(0)


## Siphon gives mana back as an event for its caster number and the staff that cast the shot,
## whoever drives it; never above that staff's maximum.
func _on_mana_refund(caster: int, at: int, amount: float) -> void:
	if number < 0 or caster != number or actor.is_down() or not is_finite(amount) or amount <= 0.0:
		return
	if at >= 0 and at < staff_count:
		if pool_holder != null:
			var pool: Caster = _pool()
			if pool != null:
				pool.pool_refund(pool_hand, amount)
			return
		_mana[at] = minf(_mana[at] + amount, max_mana_of(at))
		# Outside its step: a still prop's rows are passed over but for a mark (`Actor._rows_settled`).
		actor.view_due = true


## A cast that wound up left (`Spells`, docs/milestones/cast-timing.md): its mana is paid from the
## staff that cast it now, not at the press.
func _on_mana_spend(caster: int, at: int, amount: float) -> void:
	if number < 0 or caster != number or not is_finite(amount) or amount <= 0.0:
		return
	if at >= 0 and at < staff_count:
		_pay(at, amount)
		actor.view_due = true
