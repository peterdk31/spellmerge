class_name MulticastBase
extends SpellComponent
## A multicast card (double, triple, burst): pulls more carriers into the group being
## read, or fires the group more than once (docs/milestones/M2-staffs.md, "Reading a staff").
## Like every card it is a `.tres` in its own folder, here under `content/spells/multicasts/`.

## How the carriers of the group leave the caster.
enum Mode {
	## All together, each along the aim (or its own fan).
	TOGETHER,
	## The whole group fires `repeats` times, `repeat_interval` seconds apart.
	BURST,
}

## Carriers the group wants on top of its own one (double 1, triple 2, burst 0).
@export var extra_draws: int = 1
@export var mode: Mode = Mode.TOGETHER
## BURST only: how often the group fires in all.
@export var repeats: int = 1
## BURST only: seconds between two firings of the group.
@export var repeat_interval: float = 0.0
## Mana this card adds to the cast (the least it adds, with a `mana_share`).
@export var mana_cost: float = 0.0
## BURST only: the share of the group's mana (its payloads' too) each firing after the first costs, so
## the price grows with what is fired again (the owner, 2026-12-23). 0: only `mana_cost`.
@export var mana_share: float = 0.0
## Seconds this card adds to the cast's wind-down (`CarrierCard.wind_down`).
@export var wind_down: float = 0.0


func kind() -> StringName:
	return &"multicast"


## The mana it adds to a cast whose group costs `group_mana` without its multicast cards.
func mana_for(group_mana: float) -> float:
	return maxf(mana_cost, repeat_share() * group_mana)


## The share of the group's mana all its firings after the first cost (`mana_share` each).
func repeat_share() -> float:
	return mana_share * float(maxi(repeats, 1) - 1)


func ranges() -> Dictionary:
	var limits: Dictionary = super()
	limits.merge({
		"extra_draws": Vector2(0, 4),
		"mode": Vector2(0, Mode.size() - 1),
		"repeats": Vector2(1, 8),
		"repeat_interval": Vector2(0.0, 1.0),
		"mana_cost": Vector2(0.0, 100.0),
		"mana_share": Vector2(0.0, 1.0),
		"wind_down": Vector2(0.0, 2.0),
	})
	return limits
