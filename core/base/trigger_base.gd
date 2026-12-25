class_name TriggerBase
extends SpellComponent
## A trigger (on hit, on expire, timer): when the spell it holds fires. A spell has at
## most one; the held spell is built from the same slots, one level deeper. Held spells
## fire from the shot's position (`core/spells`, M2 part 6).

## What fires the held spell.
enum Event {
	## A shot hits a target; the held spell fires from the hit point.
	HIT,
	## A shot ends (its life runs out or it reaches a wall); the held spell fires there.
	EXPIRE,
	## Over and over while the shot lives: its payload winds up (this card's `wind_up` and the
	## payload's own; docs/milestones/cast-timing.md, T8), leaves, and the next tick starts.
	TIMER,
	# Staffs (A3, docs/milestones/M2-staffs.md). Each is run by the kit named.
	## A shield on the carrier absorbs a hit; the payload fires from there (B1, B2, B3).
	BLOCK,
	## The carrier's hit kills; the payload fires from the target (B2, B3).
	KILL,
	## At once, from the caster, when the carrier is cast (B2).
	CAST,
	## The shot hits a wall, or a move along a way (a dash) is stopped by one head on, a body it
	## carries pinned included (boss plan OB12); the payload fires from there (B1, B2).
	WALL,
	## The caster takes damage while the carrier lives; the payload fires from the caster (B2, B3).
	HURT,
	## The carrier's hit sets off a reaction; the payload fires from the target (B2, B3).
	REACTION,
	## Its staff is pressed again while the carrier lives (a new press, not a held button; ready to
	## cast or not: `Spells.press_staff`); the payload fires from where the carrier is then. The
	## one trigger the player sets off by hand: a detonation, when they choose.
	RECAST,
	## While the carrier lives, a foe of its caster (`Actors.is_foe`) comes within its payload's
	## reach of it (`CompiledSpell.Trigger.reach`): the payload winds up and fires from the carrier
	## toward that foe, and again after its wind-up while one is near (props W9b, owner 2026-11-12):
	## a proximity fuse on a bolt, a mine on a rune. It is armed only once its caster has stepped
	## away from the carrier (`SpellLasting._lc_near`; the owner, 2026-12-14), or at once on one that
	## stays on its caster (`CarrierTraits.ATTACHED`) and on a ring round the point it is cast at (a
	## `CarrierTraits.WAVE`, a pulse: round its caster it is over before they could step out of it),
	## `SpellLasting.NEAR_ARMED_AT_ONCE`. A pulse's payload is cast by its centre, so its bolt may hit
	## a caster standing there, as a timer's does (the owner, 2026-12-14: "Arm at once on a pulse").
	NEAR,
	## While the carrier lives, any staff of its caster casts (its own staff too; a cast leaving,
	## `Spells._leave`, where `cast_left` is sent): the payload fires from where the carrier is then
	## (docs/milestones/staff-language.md, L3). Heard once the cast's shots started (a cast whose
	## every shot starts in a wall is no cast), by the carriers listed before it, so a carrier never
	## hears the cast that made it; a payload is no cast, so two of them never set each
	## other off. The echo chamber: `on any cast · totem · bolt`.
	ANY_CAST,
}

## What each trigger needs to go off (`Carrier.fires`, `Carrier.fires_with`), in the rows of
## `ModifierBase.RULES` "needs": from its carrier "any" (one of these traits) and "not" (none of them), or
## "or_cards" (a card with one of these behaviours on it does instead: what a blast strikes is the
## carrier's hit, rules R4 F2); from the cards on it "cards" (one of these behaviours), "infused" (an
## infusion) and "not_cards" (none of these where they work). A trigger not here
## goes off on every carrier. A new trigger adds its line here, never per carrier or in the compiler.
const NEEDS: Dictionary = {
	Event.HIT: {"any": CarrierTraits.HIT, "or_cards": [ModifierBase.Behaviour.BLAST]},
	Event.TIMER: {"any": CarrierTraits.DURATION},
	Event.HURT: {"any": CarrierTraits.DURATION, "not": CarrierTraits.AIRBORNE | CarrierTraits.UNDER},
	Event.RECAST: {"any": CarrierTraits.DURATION, "not": CarrierTraits.UNDER},
	Event.NEAR: {"any": CarrierTraits.DURATION, "not": CarrierTraits.UNDER},
	Event.ANY_CAST: {"any": CarrierTraits.DURATION, "not": CarrierTraits.AIRBORNE | CarrierTraits.UNDER},
	Event.BLOCK: {"any": CarrierTraits.GUARD, "cards": [ModifierBase.Behaviour.SHIELD, ModifierBase.Behaviour.DEFLECT]},
	Event.KILL: {"any": CarrierTraits.HIT, "or_cards": [ModifierBase.Behaviour.BLAST]},
	Event.REACTION: {"any": CarrierTraits.HIT, "or_cards": [ModifierBase.Behaviour.BLAST], "infused": true},
	Event.WALL: {"any": CarrierTraits.PROJECTILE | CarrierTraits.RAY | CarrierTraits.TRAVEL, "not_cards": [ModifierBase.Behaviour.GHOST]},
}

## The events a carrier that lasts is listed for while it lives, and fires from where it is then
## (`Spells._lc_join`): a timer's tick, a hurt, a recast, a foe near, any cast of its caster. The one list of them.
const LIVE: Array[Event] = [Event.TIMER, Event.HURT, Event.RECAST, Event.NEAR, Event.ANY_CAST]

@export var event: Event = Event.HIT
## Seconds its payload winds up where it fired, before the payload's own cards' wind-up (every
## card has one; docs/milestones/cast-timing.md). A timer ticks over and over: each tick its
## payload winds up (this and the payload's), leaves, and the next starts, so the payload's cards
## change its pace (T8; it had a fixed `interval`); this share no other card changes, but its own
## level may (its `levels`, `CardLevels`: the Timer's tick 0.5, 0.3, 0.1 s; the owner, 2026-12-21; a
## staff or a relic may, later: T9). A trigger fires every
## time its event happens, for as long as its carrier lives (owner, 2026-10-29: no per-shot count;
## the spell runtime's per-step fire cap is the only bound).
@export var wind_up: float = 0.0


func kind() -> StringName:
	return &"trigger"


func ranges() -> Dictionary:
	var limits: Dictionary = super()
	limits.merge({
		"event": Vector2(0, Event.size() - 1),
		"wind_up": Vector2(0.0, 10.0),
	})
	return limits
