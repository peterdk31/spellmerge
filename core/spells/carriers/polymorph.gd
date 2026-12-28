class_name CarrierPolymorph
extends Carrier
## A flying shot that turns whoever it hits into a sheep for a while (`&"polymorph"`; the owner, 2026-12-27). Every
## shot card runs on it: its flight is the projectile manager's. The turning is its hit's own number
## (`CarrierCard.turns_into` to `HitProfile.turns_into`), done by Combat as the hit lands, so what stops a hit
## (a barrier, a ward) stops the turning, and the body's `Polymorph` runs it from there.


func id() -> StringName:
	return &"polymorph"


func traits() -> int:
	return CarrierTraits.PROJECTILE | CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.GUARD | CarrierTraits.FLIES


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE


func reach_of(spell: CompiledSpell) -> float:
	return spell.speed * spell.lifetime


func required_fields() -> Dictionary:
	return {
		"speed": "A polymorph shot needs a `speed` above 0.",
		"turns_into": "A polymorph shot needs a `turns_into`: what it turns a body into.",
		"turned_seconds": "A polymorph shot needs `turned_seconds` above 0: for how long.",
	}
