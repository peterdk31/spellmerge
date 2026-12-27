extends RefCounted
## What each boss fight of a playtest took (tests/bots/playtest.gd): the boss's health as it stood, how
## long it took, the damage the wizards did to it and to its adds, and what each wizard had been given by
## then beyond what it came with (cards by copies, their levels above the first, staffs, relics). A bot
## never puts a card it is given on a staff, so its damage says nothing of a grown build; what it was
## given does, beside another run's. And, by the boss's phase, how long it lasted and what the wizards lost to
## it and to what fought with it (their own and each other's spells left out).
##
##     tally.begin(wizards)                  # as the run starts
##     tally.hear(events, actors)
##     for line in tally.enter(wizards): ... # the party enters a boss's room
##     tally.step()                          # each tick of a fight, its intro over
##     tally.down(seconds)                   # the line once it is down (or the run ended there)

const ActorsScript := preload("res://core/actors/actors.gd")
const ShopScript := preload("res://bench/bots/bot_shop.gd")

## By seat: what it held as the run began.
var _had: Array[Dictionary] = []
var _boss: Actor = null
var _health: float = 0.0
var _on_boss: float = 0.0
var _on_adds: float = 0.0
var _on: bool = false
## By the boss's phase, its first at 0: the ticks it lasted, and what the wizards lost to the boss and to the rest.
var _phase_ticks: PackedInt32Array = PackedInt32Array()
var _by_boss: PackedFloat32Array = PackedFloat32Array()
var _by_rest: PackedFloat32Array = PackedFloat32Array()
var _actors: ActorsScript = null


func hear(events: EventBus, actors: ActorsScript) -> void:
	_actors = actors
	events.enemy_standing.connect(_on_enemy_standing)
	events.damage_dealt.connect(_on_damage_dealt)


func begin(wizards: Array[Actor]) -> void:
	_had.clear()
	for wizard in wizards:
		_had.append(held_by(wizard))


## The party enters a boss's room: a line a wizard of what it was given so far.
func enter(wizards: Array[Actor]) -> PackedStringArray:
	_on = true
	_health = 0.0
	_on_boss = 0.0
	_on_adds = 0.0
	_phase_ticks.clear()
	_by_boss.clear()
	_by_rest.clear()
	var lines := PackedStringArray()
	for seat in wizards.size():
		var now: Dictionary = held_by(wizards[seat])
		var had: Dictionary = _had[seat] if seat < _had.size() else {}
		var parts := PackedStringArray()
		for what: String in now:
			parts.append("%s %d" % [what, int(now[what]) - int(had.get(what, 0))])
		lines.append("given by the boss: P%d %s" % [seat + 1, ", ".join(parts)])
	return lines


## A tick of the fight.
func step() -> void:
	if _on and is_instance_valid(_boss):
		_phase_ticks[_phase()] += 1


## What the wizards lost in each phase, a line each; empty when no fight was entered.
func phase_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for phase in _phase_ticks.size():
		var minutes: float = maxf(float(_phase_ticks[phase]) / 3600.0, 1.0 / 60.0)
		out.append("boss phase %d: %.0f s, the wizards lost %.0f to it (%.0f a minute), %.0f to the rest (%.0f a minute)" % [
			phase + 1, minutes * 60.0, _by_boss[phase], _by_boss[phase] / minutes, _by_rest[phase], _by_rest[phase] / minutes])
	return out


## The boss's phase now, with a place for it in the counts.
func _phase() -> int:
	var phase: int = _boss.phases.current + 1 if is_instance_valid(_boss) and _boss.phases != null else 0
	while _phase_ticks.size() <= phase:
		_phase_ticks.append(0)
		_by_boss.append(0.0)
		_by_rest.append(0.0)
	return phase


## The boss's line after `seconds` of its fight; empty when none was under way.
func down(seconds: float) -> String:
	if not _on:
		return ""
	_on = false
	return "boss fight: %.0f s, its health %.0f, %.0f damage to it (%.1f a second), %.0f to its adds" % [seconds, _health, _on_boss, _on_boss / maxf(seconds, 1.0), _on_adds]


## What `wizard` holds: card copies, their levels above the first, staffs, relics.
static func held_by(wizard: Actor) -> Dictionary:
	var out: Dictionary = {"cards": 0, "levels": 0, "staffs": 0, "relics": 0}
	if wizard == null or wizard.inventory == null:
		return out
	var copies: Dictionary = ShopScript.copies_of(wizard.inventory)
	for key: String in copies:
		out["cards"] += int(copies[key])
	var grown: Dictionary = ShopScript.growth_of(wizard)
	out["levels"] = grown["levels"]
	out["relics"] = grown["relics"]
	out["staffs"] = wizard.inventory.copies(ItemKinds.bag_of(ItemKinds.STAFF))
	return out


func _on_enemy_standing(enemy: Node) -> void:
	var body := enemy as Actor
	if body != null and body.data != null and body.data.stagger == &"boss":
		_boss = body


func _on_damage_dealt(caster: int, target: Node, amount: float, _at: Vector2) -> void:
	var body := target as Actor
	if not _on or body == null or _actors == null:
		return
	var by := _actors.node_of(caster) as Actor if caster >= 0 else null
	if body.is_seat_body():
		if by == null or by.own_team() != ActorsScript.TEAM_WIZARDS:
			if by != null and by == _boss:
				_by_boss[_phase()] += amount
			else:
				_by_rest[_phase()] += amount
		return
	# The wizards' side's (a soul's and a totem's too), on a foe.
	if by == null or by.own_team() != ActorsScript.TEAM_WIZARDS or body.own_team() == ActorsScript.TEAM_WIZARDS:
		return
	if is_instance_valid(_boss) and body == _boss:
		_health = maxf(_health, body.health.max_health)
		_on_boss += amount
	else:
		_on_adds += amount
